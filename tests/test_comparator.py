"""Tests for sync comparator."""
import pytest
from src.sync.comparator import SyncReport, compare, generate_markdown_report


@pytest.fixture
def inventory():
    return {
        "queries": {
            "q_orders_list": {"folder": "orders"},
            "q_orders_status": {"folder": "orders"},
            "q_items_detail": {"folder": "items"},
        },
        "scripts": {
            "s_orders_update": {"folder": "orders"},
            "s_items_search": {"folder": "items"},
        },
        "ui_components": {
            "btn_save": {"screen": "orders", "subtype": "Button"},
            "t_orders": {"screen": "orders", "subtype": "Table"},
            "input_search": {"screen": "items", "subtype": "TextInput"},
        },
    }


@pytest.fixture
def local_queries():
    return {
        "q_orders_list": None,
        "q_orders_status": None,
        "q_new_feature": None,
    }


@pytest.fixture
def local_scripts():
    return {
        "s_orders_update": None,
        "s_new_handler": None,
    }


# ─── SyncReport ─────────────────────────────────────────────────────────────

def test_empty_report():
    report = SyncReport()
    assert not report.has_pending
    s = report.summary()
    assert s["queries"]["platform"] == 0


# ─── compare ────────────────────────────────────────────────────────────────

def test_compare_basic(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)

    assert "q_orders_list" in report.queries["synchronized"]
    assert "q_orders_status" in report.queries["synchronized"]
    assert "q_items_detail" in report.queries["only_platform"]
    assert "q_new_feature" in report.queries["only_local"]

    assert "s_orders_update" in report.scripts["synchronized"]
    assert "s_items_search" in report.scripts["only_platform"]
    assert "s_new_handler" in report.scripts["only_local"]


def test_compare_has_pending(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)
    assert report.has_pending


def test_compare_no_pending(inventory):
    local_q = {k: None for k in inventory["queries"]}
    local_s = {k: None for k in inventory["scripts"]}
    report = compare(inventory, local_q, local_s)
    assert not report.has_pending


def test_compare_empty_inventory():
    report = compare({}, {}, {})
    assert report.queries["synchronized"] == []
    assert not report.has_pending


def test_compare_with_mappings(inventory, local_queries, local_scripts):
    q_map = {"orders/q_orders_list.sql": "q_orders_list"}
    s_map = {"orders/s_orders_update.js": "s_orders_update"}
    report = compare(inventory, local_queries, local_scripts, q_map, s_map)
    assert "q_new_feature" in report.queries["unmapped"]
    assert "s_new_handler" in report.scripts["unmapped"]


def test_compare_ui_components(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)
    assert len(report.ui_components) == 3
    assert "orders" in report.ui_by_screen
    assert "items" in report.ui_by_screen


def test_compare_ui_by_screen_types(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)
    orders_screen = report.ui_by_screen["orders"]
    assert "Button" in orders_screen
    assert "Table" in orders_screen
    assert "btn_save" in orders_screen["Button"]


def test_summary(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)
    s = report.summary()
    assert s["queries"]["platform"] == 3
    assert s["queries"]["local"] == 3
    assert s["queries"]["synchronized"] == 2
    assert s["queries"]["only_platform"] == 1
    assert s["queries"]["only_local"] == 1
    assert s["scripts"]["platform"] == 2
    assert s["scripts"]["local"] == 2
    assert s["scripts"]["synchronized"] == 1
    assert s["ui_components"] == 3
    assert s["has_pending"] is True


# ─── generate_markdown_report ───────────────────────────────────────────────

def test_markdown_report(inventory, local_queries, local_scripts):
    report = compare(inventory, local_queries, local_scripts)
    md = generate_markdown_report(report, inventory)
    assert "# Sync Comparison" in md
    assert "q_orders_list" in md
    assert "q_new_feature" in md
    assert "ACTION NEEDED" in md
    assert "Only in Platform" in md


def test_markdown_no_pending():
    inv = {"queries": {"q_a": {}}, "scripts": {"s_a": {}}, "ui_components": {}}
    report = compare(inv, {"q_a": None}, {"s_a": None})
    md = generate_markdown_report(report, inv)
    assert "ACTION NEEDED" not in md
