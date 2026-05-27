"""Tests for SQL validator."""
import pytest
from src.validator.sql_validator import SQLValidator, summarize_results


@pytest.fixture
def validator():
    return SQLValidator()


# ─── Valid SQL ───────────────────────────────────────────────────────────────

def test_valid_select(validator):
    r = validator.validate_content("SELECT id, name FROM users LIMIT 10;", "q_test.sql")
    assert r.is_valid
    assert r.errors == []


def test_valid_insert(validator):
    r = validator.validate_content("INSERT INTO users (name) VALUES ({{ name }});", "q_test.sql")
    assert r.is_valid


def test_valid_update(validator):
    r = validator.validate_content("UPDATE users SET name = {{ name }} WHERE id = {{ id }};", "q_test.sql")
    assert r.is_valid


def test_valid_with_cte(validator):
    sql = """
    WITH estado AS (SELECT id FROM status WHERE code = {{ code }})
    UPDATE items SET status_id = (SELECT id FROM estado)
    WHERE lpn = {{ lpn }}
    RETURNING lpn;
    """
    r = validator.validate_content(sql, "q_test.sql")
    assert r.is_valid


def test_valid_complex_cte(validator):
    sql = """
    WITH estado_nuevo AS (
        SELECT status_id FROM dim_status WHERE code = {{ code }} LIMIT 1
    ),
    update_item AS (
        UPDATE pedido_item SET status_id = (SELECT status_id FROM estado_nuevo)
        WHERE request_id = {{ request_id }} AND lpn = {{ lpn }}
        RETURNING request_id, lpn
    ),
    restore AS (
        UPDATE physical_item SET available = true
        WHERE lpn = {{ lpn }}
          AND NOT EXISTS (SELECT 1 FROM sale WHERE lpn = {{ lpn }})
        RETURNING lpn
    )
    SELECT * FROM update_item;
    """
    r = validator.validate_content(sql, "q_test.sql")
    assert r.is_valid


# ─── Template params in comments ────────────────────────────────────────────

def test_params_in_comment(validator):
    sql = "-- Params: {{ request_id }}\nSELECT 1;"
    r = validator.validate_content(sql, "q_test.sql")
    assert not r.is_valid
    assert any("Comment contains template params" in e for e in r.errors)


def test_params_in_code_ok(validator):
    sql = "SELECT * FROM users WHERE id = {{ user_id }} LIMIT 1;"
    r = validator.validate_content(sql, "q_test.sql")
    assert r.is_valid


def test_no_params_in_comment(validator):
    sql = "-- Params: request_id, lpn (via additionalScope)\nSELECT 1;"
    r = validator.validate_content(sql, "q_test.sql")
    assert r.is_valid


# ─── Balanced parentheses ───────────────────────────────────────────────────

def test_unbalanced_parens(validator):
    r = validator.validate_content("SELECT (a, (b FROM t;", "q_test.sql")
    assert not r.is_valid
    assert any("Unbalanced parentheses" in e for e in r.errors)


def test_balanced_parens(validator):
    r = validator.validate_content("SELECT (a), (b) FROM t LIMIT 1;", "q_test.sql")
    assert r.is_valid


# ─── Balanced quotes ────────────────────────────────────────────────────────

def test_unbalanced_quotes(validator):
    r = validator.validate_content("SELECT 'hello FROM t;", "q_test.sql")
    assert not r.is_valid
    assert any("Unbalanced single quotes" in e for e in r.errors)


# ─── No SQL keyword ────────────────────────────────────────────────────────

def test_no_sql_keyword(validator):
    r = validator.validate_content("This is not SQL at all", "q_test.sql")
    assert not r.is_valid
    assert any("No valid SQL keyword" in e for e in r.errors)


def test_empty_file(validator):
    r = validator.validate_content("", "q_test.sql")
    assert r.is_valid  # empty is ok


# ─── Parameter format ───────────────────────────────────────────────────────

def test_valid_param_format(validator):
    r = validator.validate_content("SELECT {{ user_id }};", "q_test.sql")
    assert r.is_valid


def test_valid_dotted_param(validator):
    r = validator.validate_content("SELECT {{ item.campo }};", "q_test.sql")
    assert r.is_valid


# ─── Naming conventions ────────────────────────────────────────────────────

def test_naming_q_prefix(validator):
    r = validator.validate_content("SELECT 1;", "q_test.sql")
    assert all("naming convention" not in w for w in r.warnings)


def test_naming_no_prefix(validator):
    r = validator.validate_content("SELECT 1;", "test.sql")
    assert any("naming convention" in w for w in r.warnings)


# ─── Best practices ────────────────────────────────────────────────────────

def test_select_star_warning(validator):
    r = validator.validate_content("SELECT * FROM users LIMIT 10;", "q_test.sql")
    assert any("SELECT *" in w for w in r.warnings)


def test_no_limit_warning(validator):
    r = validator.validate_content("SELECT id FROM users;", "q_test.sql")
    assert any("LIMIT" in w for w in r.warnings)


def test_no_limit_ok_for_insert(validator):
    r = validator.validate_content("INSERT INTO users (name) VALUES ('test');", "q_test.sql")
    assert all("LIMIT" not in w for w in r.warnings)


def test_no_limit_ok_for_update(validator):
    r = validator.validate_content("UPDATE users SET name = 'test';", "q_test.sql")
    assert all("LIMIT" not in w for w in r.warnings)


# ─── Encoding ──────────────────────────────────────────────────────────────

def test_accented_in_comment(validator):
    sql = "-- Obtener dirección del almacén\nSELECT 1;"
    r = validator.validate_content(sql, "q_test.sql")
    assert any("Accented characters" in w for w in r.warnings)


def test_no_accented(validator):
    sql = "-- Obtener direccion del almacen\nSELECT 1;"
    r = validator.validate_content(sql, "q_test.sql")
    assert all("Accented" not in w for w in r.warnings)


# ─── Summarize ──────────────────────────────────────────────────────────────

def test_summarize_all_pass(validator):
    results = [
        validator.validate_content("SELECT 1;", "q_a.sql"),
        validator.validate_content("SELECT 2;", "q_b.sql"),
    ]
    s = summarize_results(results)
    assert s["total_files"] == 2
    assert s["passed"] == 2
    assert s["failed"] == 0
    assert s["all_valid"] is True


def test_summarize_with_errors(validator):
    results = [
        validator.validate_content("SELECT 1;", "q_a.sql"),
        validator.validate_content("not sql", "q_b.sql"),
    ]
    s = summarize_results(results)
    assert s["total_files"] == 2
    assert s["passed"] == 1
    assert s["failed"] == 1
    assert s["all_valid"] is False
