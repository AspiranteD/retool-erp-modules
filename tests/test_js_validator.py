"""Tests for JS validator."""
import pytest
from src.validator.js_validator import JSValidator


@pytest.fixture
def validator():
    return JSValidator()


# ─── Valid scripts ──────────────────────────────────────────────────────────

def test_valid_script(validator):
    js = """
    const row = t_table.selectedRow;
    if (!row) { return; }
    await q_query.trigger({ additionalScope: { id: row.id } });
    utils.showNotification({
        title: 'Done',
        description: 'OK',
        notificationType: 'success',
        duration: 3
    });
    """
    r = validator.validate_content(js, "s_test.js")
    assert r.is_valid


# ─── Template params in comments ────────────────────────────────────────────

def test_params_in_comment(validator):
    js = '// Data: {{ my_query.data }}\nconst x = 1;'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any("template params" in e for e in r.errors)


def test_no_params_in_comment(validator):
    js = '// Data: my_query.data (wrapped in double braces)\nconst x = 1;'
    r = validator.validate_content(js, "s_test.js")
    assert r.is_valid


def test_params_in_code_ok(validator):
    js = 'const x = {{ my_var }};'
    r = validator.validate_content(js, "s_test.js")
    assert all("template params" not in e for e in r.errors)


# ─── Function return ────────────────────────────────────────────────────────

def test_function_return(validator):
    js = 'async function myHandler() { }\nreturn myHandlerFunction;'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any("clone result" in e for e in r.errors)


def test_return_value_ok(validator):
    js = 'return { status: "ok" };'
    r = validator.validate_content(js, "s_test.js")
    assert all("clone" not in e for e in r.errors)


# ─── Notification API ──────────────────────────────────────────────────────

def test_notification_positional_args(validator):
    js = 'utils.showNotification("Error", "error");'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any("positional args" in e for e in r.errors)


def test_notification_object_ok(validator):
    js = "utils.showNotification({ title: 'OK', notificationType: 'success' });"
    r = validator.validate_content(js, "s_test.js")
    assert all("positional" not in e for e in r.errors)


# ─── Modal API ──────────────────────────────────────────────────────────────

def test_modal_open(validator):
    js = 'm_modal.open();'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any(".open()" in e for e in r.errors)


def test_modal_close(validator):
    js = 'm_modal.close();'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any(".close()" in e for e in r.errors)


def test_modal_setHidden(validator):
    js = 'm_modal.setHidden(true);'
    r = validator.validate_content(js, "s_test.js")
    assert not r.is_valid
    assert any(".setHidden()" in e for e in r.errors)


def test_modal_show_ok(validator):
    js = 'm_modal.show();'
    r = validator.validate_content(js, "s_test.js")
    assert all("modal" not in e.lower() for e in r.errors)


def test_modal_hide_ok(validator):
    js = 'm_modal.hide();'
    r = validator.validate_content(js, "s_test.js")
    assert all("modal" not in e.lower() for e in r.errors)


# ─── Naming ─────────────────────────────────────────────────────────────────

def test_naming_s_prefix(validator):
    r = validator.validate_content("const x = 1;", "s_test.js")
    assert all("naming" not in w for w in r.warnings)


def test_naming_tf_prefix(validator):
    r = validator.validate_content("const x = 1;", "tf_test.js")
    assert all("naming" not in w for w in r.warnings)


def test_naming_bad_prefix(validator):
    r = validator.validate_content("const x = 1;", "test.js")
    assert any("naming" in w for w in r.warnings)
