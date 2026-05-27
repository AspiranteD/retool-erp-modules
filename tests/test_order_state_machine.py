"""Tests for order state machine."""
import pytest
from src.patterns.sql.order_state_machine import (
    compute_state_transition, validate_substitution,
    compute_health_status, CANCEL_STATE, VALID_WAREHOUSE_STATES,
    HEALTH_COLORS,
)


# ─── State Transitions ─────────────────────────────────────────────────────

def test_transition_to_cancel_restores_availability():
    t = compute_state_transition(
        "REQ1", "LPN1", "CANCELAR", "BUSCAR",
        has_sale=False, has_other_active_orders=False, is_available=False,
    )
    assert t.new_state == "CANCELAR"
    assert t.availability_action == "AVAILABILITY_RESTORED"


def test_transition_to_cancel_no_restore_if_sold():
    t = compute_state_transition(
        "REQ1", "LPN1", "CANCELAR", "BUSCAR",
        has_sale=True, has_other_active_orders=False, is_available=False,
    )
    assert t.availability_action is None


def test_transition_to_cancel_no_restore_if_other_order():
    t = compute_state_transition(
        "REQ1", "LPN1", "CANCELAR", "BUSCAR",
        has_sale=False, has_other_active_orders=True, is_available=False,
    )
    assert t.availability_action is None


def test_transition_from_cancel_reserves():
    t = compute_state_transition(
        "REQ1", "LPN1", "BUSCAR", "CANCELAR",
        has_sale=False, has_other_active_orders=False, is_available=True,
    )
    assert t.new_state == "BUSCAR"
    assert t.availability_action == "ITEM_RESERVED"


def test_transition_from_cancel_not_available():
    t = compute_state_transition(
        "REQ1", "LPN1", "BUSCAR", "CANCELAR",
        has_sale=False, has_other_active_orders=False, is_available=False,
    )
    assert t.availability_action is None


def test_transition_normal_no_side_effect():
    t = compute_state_transition(
        "REQ1", "LPN1", "ENCONTRADO", "BUSCAR",
        has_sale=False, has_other_active_orders=False, is_available=False,
    )
    assert t.new_state == "ENCONTRADO"
    assert t.availability_action is None


def test_transition_cancel_to_cancel():
    t = compute_state_transition(
        "REQ1", "LPN1", "CANCELAR", "CANCELAR",
        has_sale=False, has_other_active_orders=False, is_available=False,
    )
    assert t.availability_action is None


def test_transition_invalid_state():
    with pytest.raises(ValueError, match="Invalid state"):
        compute_state_transition(
            "REQ1", "LPN1", "INVALID", "BUSCAR",
            has_sale=False, has_other_active_orders=False, is_available=False,
        )


def test_all_valid_states():
    for state in VALID_WAREHOUSE_STATES:
        t = compute_state_transition(
            "REQ1", "LPN1", state, "BUSCAR",
            has_sale=False, has_other_active_orders=False, is_available=False,
        )
        assert t.new_state == state


# ─── Substitution Validation ───────────────────────────────────────────────

def test_substitution_valid():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=False,
    )
    assert v.is_valid
    assert v.error is None


def test_substitution_same_item():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN1",
        original_in_order=True, new_already_in_order=False,
    )
    assert not v.is_valid
    assert "same as original" in v.error


def test_substitution_original_not_in_order():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=False, new_already_in_order=False,
    )
    assert not v.is_valid
    assert "not found in order" in v.error
    assert not v.original_in_order


def test_substitution_new_already_in_order():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=True,
    )
    assert not v.is_valid
    assert "already in this order" in v.error
    assert v.new_already_in_order


def test_substitution_new_in_other_order():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=False,
        new_in_other_active_order="REQ99",
        new_order_name="Order #99",
    )
    assert not v.is_valid
    assert "reserved" in v.error
    assert v.affected_order_id == "REQ99"
    assert v.affected_order_name == "Order #99"


def test_substitution_price_diff():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=False,
        order_price=100.0, new_listing_price=200.0,
    )
    assert v.is_valid
    assert v.price_diff_pct == pytest.approx(1.0)


def test_substitution_weight_diff():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=False,
        original_weight=2.0, new_weight=5.0,
    )
    assert v.is_valid
    assert v.weight_diff_kg == pytest.approx(3.0)


def test_substitution_no_price_diff_when_zero():
    v = validate_substitution(
        "REQ1", "LPN1", "LPN2",
        original_in_order=True, new_already_in_order=False,
        order_price=0, new_listing_price=50.0,
    )
    assert v.price_diff_pct is None


# ─── Health Status ──────────────────────────────────────────────────────────

def test_health_optimal():
    h = compute_health_status(100, 5, 3, 2)
    assert h["status"] == "OPTIMAL"
    assert h["color"] == HEALTH_COLORS["OPTIMAL"]


def test_health_warning_overdue():
    h = compute_health_status(100, 5, 10, 2)
    assert h["status"] == "WARNING"


def test_health_warning_expiring():
    h = compute_health_status(100, 20, 3, 2)
    assert h["status"] == "WARNING"


def test_health_critical():
    h = compute_health_status(100, 5, 25, 2)
    assert h["status"] == "CRITICAL"
    assert h["color"] == HEALTH_COLORS["CRITICAL"]


def test_health_boundary_warning():
    h = compute_health_status(100, 15, 5, 0)
    assert h["status"] == "OPTIMAL"

    h = compute_health_status(100, 16, 5, 0)
    assert h["status"] == "WARNING"


def test_health_boundary_critical():
    h = compute_health_status(100, 0, 20, 0)
    assert h["status"] == "WARNING"

    h = compute_health_status(100, 0, 21, 0)
    assert h["status"] == "CRITICAL"


def test_health_all_fields():
    h = compute_health_status(50, 3, 1, 5)
    assert h["total_active"] == 50
    assert h["expiring_today"] == 3
    assert h["overdue_search"] == 1
    assert h["pending_cancel"] == 5


def test_health_colors():
    assert HEALTH_COLORS["CRITICAL"] == "#EF4444"
    assert HEALTH_COLORS["WARNING"] == "#F59E0B"
    assert HEALTH_COLORS["OPTIMAL"] == "#10B981"
