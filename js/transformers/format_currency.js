/**
 * Currency formatting helpers for Retool components.
 * Supports EUR (primary) and USD with locale-aware formatting.
 *
 * @usage In a Retool transformer, reference as {{ formatCurrency.value }}
 */

const EUR_FORMATTER = new Intl.NumberFormat("es-ES", {
  style: "currency",
  currency: "EUR",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const USD_FORMATTER = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

/**
 * @param {number} amount
 * @param {string} [currency='EUR']
 * @returns {string} Formatted currency string
 */
function formatAmount(amount, currency = "EUR") {
  if (amount == null || isNaN(amount)) return "—";
  return currency === "USD"
    ? USD_FORMATTER.format(amount)
    : EUR_FORMATTER.format(amount);
}

/**
 * @param {number} amount
 * @returns {string} Compact format (e.g., "1.2K", "3.5M")
 */
function formatCompact(amount) {
  if (amount == null || isNaN(amount)) return "—";
  if (Math.abs(amount) >= 1_000_000) return (amount / 1_000_000).toFixed(1) + "M€";
  if (Math.abs(amount) >= 1_000) return (amount / 1_000).toFixed(1) + "K€";
  return EUR_FORMATTER.format(amount);
}

/**
 * @param {number} value  Decimal ratio (e.g., 0.15 for 15%)
 * @returns {string} Formatted percentage
 */
function formatPercentage(value) {
  if (value == null || isNaN(value)) return "—";
  return (value * 100).toFixed(1) + "%";
}

const data = {{ tableQuery.data }};
const currencyColumns = {{ currencyColumns.value }} || ["sale_price", "final_price", "scraped_price"];

return data.map((row) => {
  const formatted = { ...row };
  currencyColumns.forEach((col) => {
    if (col in row) {
      formatted[col + "_display"] = formatAmount(row[col]);
      formatted[col + "_compact"] = formatCompact(row[col]);
    }
  });
  return formatted;
});
