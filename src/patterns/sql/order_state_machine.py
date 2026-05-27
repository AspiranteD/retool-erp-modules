"""
Order state machine with availability management.

Implements the complex state transition logic for warehouse orders:
  - State update with availability side effects
  - Transition TO cancel: restore item availability
    (only if no sale exists AND no other active order uses the item)
  - Transition FROM cancel: reserve item (set available=false)
  - Substitution validation and execution (multi-step wizard)
  - Health status calculation with thresholds

All operations are expressed as pure functions that generate
SQL-compatible state transitions, decoupled from any specific ORM.
"""
import logging
from dataclasses import dataclass
from typing import Any, Dict, List, Optional, Tuple

logger = logging.getLogger(__name__)


@dataclass
class StateTransition:
    """Result of a state transition."""
    request_id: str
    lpn: str
    new_state: str
    availability_action: Optional[str] = None


CANCEL_STATE = "CANCELAR"

VALID_WAREHOUSE_STATES = {
    "BUSCAR", "ENCONTRADO", "PREPARADO", "ESPERANDO", "CANCELAR",
}


def compute_state_transition(
    request_id: str,
    lpn: str,
    new_state: str,
    current_state: str,
    has_sale: bool,
    has_other_active_orders: bool,
    is_available: bool,
) -> StateTransition:
    """
    Compute the state transition and availability side effects.

    Rules:
      1. Transition TO CANCELAR from non-cancel:
         Restore availability IF no sale AND no other active order
      2. Transition FROM CANCELAR to non-cancel:
         Reserve item (available=false)
      3. All other transitions: no availability change

    This mirrors the CTE-based SQL approach:
      WITH estado_nuevo AS (...),
           update_pedido AS (...),
           restore_availability AS (...),
           reserve_item AS (...)
    """
    if new_state not in VALID_WAREHOUSE_STATES:
        raise ValueError(f"Invalid state: {new_state}. Valid: {sorted(VALID_WAREHOUSE_STATES)}")

    transition = StateTransition(
        request_id=request_id,
        lpn=lpn,
        new_state=new_state,
    )

    if new_state == CANCEL_STATE and current_state != CANCEL_STATE:
        if not has_sale and not has_other_active_orders:
            transition.availability_action = "AVAILABILITY_RESTORED"

    elif new_state != CANCEL_STATE and current_state == CANCEL_STATE:
        if is_available:
            transition.availability_action = "ITEM_RESERVED"

    return transition


@dataclass
class SubstitutionValidation:
    """Result of validating a substitution."""
    is_valid: bool
    error: Optional[str] = None
    new_already_in_order: bool = False
    original_in_order: bool = True
    affected_order_id: Optional[str] = None
    affected_order_name: Optional[str] = None
    price_diff_pct: Optional[float] = None
    weight_diff_kg: Optional[float] = None


def validate_substitution(
    request_id: str,
    lpn_original: str,
    lpn_new: str,
    original_in_order: bool,
    new_already_in_order: bool,
    new_in_other_active_order: Optional[str] = None,
    new_order_name: Optional[str] = None,
    order_price: float = 0,
    new_listing_price: float = 0,
    original_weight: float = 0,
    new_weight: float = 0,
) -> SubstitutionValidation:
    """
    Validate a substitution before executing it.

    Checks:
      1. Original LPN must be in the order
      2. New LPN must not already be in the same order
      3. New LPN must not be in another active order
      4. Same-item substitution is not allowed
      5. Compute price/weight warnings
    """
    if lpn_original == lpn_new:
        return SubstitutionValidation(
            is_valid=False, error="Substitute is the same as original"
        )

    if not original_in_order:
        return SubstitutionValidation(
            is_valid=False,
            error=f"{lpn_original} not found in order {request_id}",
            original_in_order=False,
        )

    if new_already_in_order:
        return SubstitutionValidation(
            is_valid=False,
            error=f"{lpn_new} already in this order",
            new_already_in_order=True,
        )

    if new_in_other_active_order:
        return SubstitutionValidation(
            is_valid=False,
            error=f"{lpn_new} reserved in order '{new_order_name or new_in_other_active_order}'",
            affected_order_id=new_in_other_active_order,
            affected_order_name=new_order_name,
        )

    price_diff = None
    if order_price > 0 and new_listing_price > 0:
        price_diff = abs(new_listing_price - order_price) / order_price

    weight_diff = None
    if original_weight > 0 and new_weight > 0:
        weight_diff = new_weight - original_weight

    return SubstitutionValidation(
        is_valid=True,
        price_diff_pct=price_diff,
        weight_diff_kg=weight_diff,
    )


HEALTH_THRESHOLDS = {
    "CRITICAL": {"overdue_search": 20},
    "WARNING": {"overdue_search": 5, "expiring_today": 15},
}

HEALTH_COLORS = {
    "CRITICAL": "#EF4444",
    "WARNING": "#F59E0B",
    "OPTIMAL": "#10B981",
}


def compute_health_status(
    total_active: int,
    expiring_today: int,
    overdue_search: int,
    pending_cancel: int,
) -> Dict[str, Any]:
    """
    Calculate warehouse health status from order metrics.

    Thresholds:
      CRITICAL: overdue_search > 20
      WARNING: overdue_search > 5 OR expiring_today > 15
      OPTIMAL: everything else
    """
    if overdue_search > HEALTH_THRESHOLDS["CRITICAL"]["overdue_search"]:
        status = "CRITICAL"
    elif (
        overdue_search > HEALTH_THRESHOLDS["WARNING"]["overdue_search"]
        or expiring_today > HEALTH_THRESHOLDS["WARNING"]["expiring_today"]
    ):
        status = "WARNING"
    else:
        status = "OPTIMAL"

    return {
        "total_active": total_active,
        "expiring_today": expiring_today,
        "overdue_search": overdue_search,
        "pending_cancel": pending_cancel,
        "status": status,
        "color": HEALTH_COLORS[status],
    }
