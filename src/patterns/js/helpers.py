"""
Shared helper functions (Python equivalents of JS ERP helpers).

Portable implementations of the utility functions shared across
multiple ERP scripts. In the original system, these are JS functions
that must be copy-pasted into each script (the platform doesn't
support shared JS modules natively).

Functions:
  - format_phone: add Spain +34 prefix
  - format_date_sql: Date -> YYYY-MM-DD
  - format_time_sql: Date -> HH:MM:SS
  - parse_decimal: handle comma-or-dot decimals (Spanish locale)
  - condition_requires_description: CON_TARA/PARA_PIEZAS need 50+ chars
  - validate_condition_description: check min length for defect states
"""
import logging
import re
from datetime import datetime
from typing import Optional

logger = logging.getLogger(__name__)

SPAIN_PREFIX = "+34"

CONDITIONS_REQUIRING_DESCRIPTION = {"CON_TARA", "PARA_PIEZAS"}
MIN_DESCRIPTION_LENGTH = 50


def format_phone(phone: Optional[str]) -> str:
    """
    Format phone number with Spain international prefix (+34).

    Handles:
      "612345678"    -> "+34612345678"
      "34612345678"  -> "+34612345678"
      "+34612345678" -> "+34612345678"
      ""             -> ""
      None           -> ""
    """
    if not phone:
        return ""
    phone = str(phone).strip()
    if not phone:
        return ""
    if phone.startswith("+"):
        return phone
    if phone.startswith("34"):
        return "+" + phone
    return SPAIN_PREFIX + phone


def format_date_sql(dt: Optional[datetime]) -> Optional[str]:
    """Convert datetime to YYYY-MM-DD format."""
    if dt is None:
        return None
    if isinstance(dt, str):
        try:
            dt = datetime.fromisoformat(dt)
        except ValueError:
            return None
    return dt.strftime("%Y-%m-%d")


def format_time_sql(dt: Optional[datetime]) -> Optional[str]:
    """Convert datetime to HH:MM:SS format."""
    if dt is None:
        return None
    if isinstance(dt, str):
        try:
            dt = datetime.fromisoformat(dt)
        except ValueError:
            return None
    return dt.strftime("%H:%M:%S")


def format_decimal_comma(value, decimals: int = 2) -> str:
    """
    Format number for display with comma as decimal separator.

    Spanish locale uses comma (4,50) instead of dot (4.50).
    """
    if value is None or value == "":
        return ""
    try:
        n = float(value)
    except (ValueError, TypeError):
        return str(value)
    return f"{n:.{decimals}f}".replace(".", ",")


def parse_decimal(value) -> Optional[float]:
    """
    Parse decimal from string, accepting both comma and dot.

    Handles Spanish locale (4,5) and international (4.5).
    """
    if value is None:
        return None
    s = str(value).strip().replace(",", ".")
    try:
        return float(s)
    except ValueError:
        return None


def condition_requires_description(condition_code: str) -> bool:
    """Check if a condition code requires a detailed description."""
    return str(condition_code or "").strip().upper() in CONDITIONS_REQUIRING_DESCRIPTION


def validate_condition_description(
    condition_code: str,
    description: str,
    min_chars: int = MIN_DESCRIPTION_LENGTH,
) -> bool:
    """
    Validate that the description meets minimum requirements.

    CON_TARA and PARA_PIEZAS require at least 50 characters
    describing the defect. Other conditions don't require it.
    """
    if not condition_requires_description(condition_code):
        return True
    return len(str(description or "").strip()) >= min_chars


def should_disable_save_button(
    condition_code: str,
    description: str,
    min_chars: int = MIN_DESCRIPTION_LENGTH,
) -> bool:
    """
    Determine if the save button should be disabled.

    Used in modals where defect conditions require a detailed description
    before the operator can save.
    """
    if not condition_requires_description(condition_code):
        return False
    return len(str(description or "").strip()) < min_chars
