/**
 * Maps status strings to color-coded badge configurations.
 * Returns objects with { label, color, bgColor, icon } for Retool components.
 *
 * @usage Reference in table column custom rendering or stat cards.
 */

const STATUS_CONFIG = {
  // Listing statuses
  ACTIVE:     { label: "Active",     color: "#166534", bgColor: "#dcfce7", icon: "✓" },
  SOLD:       { label: "Sold",       color: "#1e40af", bgColor: "#dbeafe", icon: "💰" },
  RESERVED:   { label: "Reserved",   color: "#92400e", bgColor: "#fef3c7", icon: "🔒" },
  BANNED:     { label: "Banned",     color: "#991b1b", bgColor: "#fee2e2", icon: "⛔" },
  EXPIRED:    { label: "Expired",    color: "#6b7280", bgColor: "#f3f4f6", icon: "⏰" },
  NOT_LISTED: { label: "Not Listed", color: "#6b7280", bgColor: "#f9fafb", icon: "—" },

  // Order statuses
  pending:    { label: "Pending",    color: "#d97706", bgColor: "#fffbeb", icon: "⏳" },
  confirmed:  { label: "Confirmed",  color: "#2563eb", bgColor: "#eff6ff", icon: "✓" },
  shipped:    { label: "Shipped",    color: "#7c3aed", bgColor: "#f5f3ff", icon: "📦" },
  delivered:  { label: "Delivered",  color: "#059669", bgColor: "#ecfdf5", icon: "✅" },
  completed:  { label: "Completed",  color: "#166534", bgColor: "#dcfce7", icon: "🎉" },
  cancelled:  { label: "Cancelled",  color: "#991b1b", bgColor: "#fee2e2", icon: "✗" },
  refunded:   { label: "Refunded",   color: "#be185d", bgColor: "#fce7f3", icon: "↩" },

  // Urgency levels
  CRITICAL:   { label: "Critical",   color: "#ffffff", bgColor: "#dc2626", icon: "🔴" },
  URGENT:     { label: "Urgent",     color: "#991b1b", bgColor: "#fee2e2", icon: "🟠" },
  WARNING:    { label: "Warning",    color: "#92400e", bgColor: "#fef3c7", icon: "🟡" },
  NORMAL:     { label: "Normal",     color: "#166534", bgColor: "#dcfce7", icon: "🟢" },

  // Enrichment statuses
  COMPLETE:    { label: "Complete",    color: "#166534", bgColor: "#dcfce7", icon: "✓" },
  PARTIAL:     { label: "Partial",     color: "#d97706", bgColor: "#fffbeb", icon: "◐" },
  PENDING:     { label: "Pending",     color: "#6b7280", bgColor: "#f3f4f6", icon: "…" },
  NOT_STARTED: { label: "Not Started", color: "#6b7280", bgColor: "#f9fafb", icon: "—" },
  IN_PROGRESS: { label: "In Progress", color: "#2563eb", bgColor: "#eff6ff", icon: "⏳" },

  // Health statuses
  HEALTHY:    { label: "Healthy",    color: "#166534", bgColor: "#dcfce7", icon: "💚" },
  AT_RISK:    { label: "At Risk",    color: "#991b1b", bgColor: "#fee2e2", icon: "❗" },
};

const FALLBACK = { label: "Unknown", color: "#6b7280", bgColor: "#f3f4f6", icon: "?" };

/**
 * @param {string} status
 * @returns {{ label: string, color: string, bgColor: string, icon: string }}
 */
function getBadge(status) {
  return STATUS_CONFIG[status] || { ...FALLBACK, label: status };
}

const data = {{ query.data }};
const statusColumn = {{ statusColumn.value }} || "listing_status";

return data.map((row) => ({
  ...row,
  _badge: getBadge(row[statusColumn]),
  _badge_html: (() => {
    const b = getBadge(row[statusColumn]);
    return `<span style="background:${b.bgColor};color:${b.color};padding:2px 8px;border-radius:12px;font-size:12px;font-weight:600;">${b.icon} ${b.label}</span>`;
  })(),
}));
