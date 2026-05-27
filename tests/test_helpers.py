"""Tests for shared helpers."""
import pytest
from datetime import datetime
from src.patterns.js.helpers import (
    format_phone, format_date_sql, format_time_sql,
    format_decimal_comma, parse_decimal,
    condition_requires_description,
    validate_condition_description,
    should_disable_save_button,
    SPAIN_PREFIX, MIN_DESCRIPTION_LENGTH,
)


# ─── format_phone ──────────────────────────────────────────────────────────

def test_phone_9_digits():
    assert format_phone("612345678") == "+34612345678"


def test_phone_with_34():
    assert format_phone("34612345678") == "+34612345678"


def test_phone_with_plus34():
    assert format_phone("+34612345678") == "+34612345678"


def test_phone_with_other_prefix():
    assert format_phone("+44123456") == "+44123456"


def test_phone_empty():
    assert format_phone("") == ""
    assert format_phone(None) == ""


def test_phone_whitespace():
    assert format_phone("  612345678  ") == "+34612345678"


def test_phone_numeric():
    assert format_phone(612345678) == "+34612345678"


# ─── format_date_sql ───────────────────────────────────────────────────────

def test_date_from_datetime():
    dt = datetime(2026, 3, 15, 10, 30, 0)
    assert format_date_sql(dt) == "2026-03-15"


def test_date_from_string():
    assert format_date_sql("2026-03-15T10:30:00") == "2026-03-15"


def test_date_none():
    assert format_date_sql(None) is None


def test_date_invalid_string():
    assert format_date_sql("not-a-date") is None


# ─── format_time_sql ───────────────────────────────────────────────────────

def test_time_from_datetime():
    dt = datetime(2026, 3, 15, 10, 30, 45)
    assert format_time_sql(dt) == "10:30:45"


def test_time_none():
    assert format_time_sql(None) is None


def test_time_invalid():
    assert format_time_sql("invalid") is None


# ─── format_decimal_comma ──────────────────────────────────────────────────

def test_decimal_comma_basic():
    assert format_decimal_comma(4.5) == "4,50"


def test_decimal_comma_zero():
    assert format_decimal_comma(0) == "0,00"


def test_decimal_comma_custom_decimals():
    assert format_decimal_comma(4.5, 1) == "4,5"


def test_decimal_comma_none():
    assert format_decimal_comma(None) == ""


def test_decimal_comma_empty_string():
    assert format_decimal_comma("") == ""


def test_decimal_comma_string_number():
    assert format_decimal_comma("4.5") == "4,50"


def test_decimal_comma_invalid():
    assert format_decimal_comma("abc") == "abc"


# ─── parse_decimal ─────────────────────────────────────────────────────────

def test_parse_dot():
    assert parse_decimal("4.5") == 4.5


def test_parse_comma():
    assert parse_decimal("4,5") == 4.5


def test_parse_integer():
    assert parse_decimal("10") == 10.0


def test_parse_none():
    assert parse_decimal(None) is None


def test_parse_invalid():
    assert parse_decimal("abc") is None


def test_parse_whitespace():
    assert parse_decimal("  4,5  ") == 4.5


def test_parse_number():
    assert parse_decimal(4.5) == 4.5


# ─── condition_requires_description ────────────────────────────────────────

def test_con_tara_requires():
    assert condition_requires_description("CON_TARA") is True


def test_para_piezas_requires():
    assert condition_requires_description("PARA_PIEZAS") is True


def test_perfecto_no_require():
    assert condition_requires_description("PERFECTO") is False


def test_unknown_no_require():
    assert condition_requires_description("UNKNOWN") is False


def test_empty_no_require():
    assert condition_requires_description("") is False
    assert condition_requires_description(None) is False


def test_case_insensitive():
    assert condition_requires_description("con_tara") is True


# ─── validate_condition_description ────────────────────────────────────────

def test_validate_perfecto_no_description():
    assert validate_condition_description("PERFECTO", "") is True


def test_validate_con_tara_empty():
    assert validate_condition_description("CON_TARA", "") is False


def test_validate_con_tara_short():
    assert validate_condition_description("CON_TARA", "Short") is False


def test_validate_con_tara_long_enough():
    desc = "A" * MIN_DESCRIPTION_LENGTH
    assert validate_condition_description("CON_TARA", desc) is True


def test_validate_para_piezas_exact_min():
    desc = "X" * MIN_DESCRIPTION_LENGTH
    assert validate_condition_description("PARA_PIEZAS", desc) is True


def test_validate_custom_min():
    assert validate_condition_description("CON_TARA", "12345", min_chars=5) is True
    assert validate_condition_description("CON_TARA", "1234", min_chars=5) is False


def test_validate_none_description():
    assert validate_condition_description("CON_TARA", None) is False


# ─── should_disable_save_button ────────────────────────────────────────────

def test_disable_perfecto():
    assert should_disable_save_button("PERFECTO", "") is False


def test_disable_con_tara_empty():
    assert should_disable_save_button("CON_TARA", "") is True


def test_disable_con_tara_valid():
    desc = "B" * MIN_DESCRIPTION_LENGTH
    assert should_disable_save_button("CON_TARA", desc) is False


def test_disable_para_piezas_short():
    assert should_disable_save_button("PARA_PIEZAS", "short") is True
