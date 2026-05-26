/**
 * Bulk price update action — applies price changes to selected listings.
 * Validates inputs, calls the backend API, and returns a summary of results.
 *
 * @usage Triggered from the Pricing Optimizer module after reviewing suggested prices.
 */

const selectedRows = {{ pricingTable.selectedRows }};
const updateMode = {{ updateMode.value }}; // 'suggested' | 'percentage' | 'fixed'
const percentageChange = parseFloat({{ percentageInput.value }}) || 0;
const fixedPrice = parseFloat({{ fixedPriceInput.value }}) || 0;
const API_BASE = {{ retoolContext.apiBaseUrl }};

if (!selectedRows || selectedRows.length === 0) {
  return { success: false, error: "No items selected for price update." };
}

/**
 * @param {Object} row
 * @returns {number|null} New price based on update mode
 */
function calculateNewPrice(row) {
  switch (updateMode) {
    case "suggested":
      return row.suggested_price;
    case "percentage": {
      const current = parseFloat(row.current_price) || 0;
      return Math.round(current * (1 + percentageChange / 100) * 100) / 100;
    }
    case "fixed":
      return fixedPrice;
    default:
      return null;
  }
}

const updates = selectedRows
  .map((row) => {
    const newPrice = calculateNewPrice(row);
    if (newPrice == null || newPrice <= 0) {
      return { lpn: row.lpn, status: "skipped", reason: "Invalid price" };
    }
    if (newPrice === parseFloat(row.current_price)) {
      return { lpn: row.lpn, status: "skipped", reason: "No change" };
    }
    return {
      lpn: row.lpn,
      platform: row.platform,
      old_price: parseFloat(row.current_price),
      new_price: newPrice,
      status: "pending",
    };
  })
  .filter((u) => u.status !== "skipped" || true);

const pendingUpdates = updates.filter((u) => u.status === "pending");

const results = [];
for (const update of pendingUpdates) {
  try {
    const response = await fetch(`${API_BASE}/api/listings/${update.lpn}/price`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        new_price: update.new_price,
        platform: update.platform,
      }),
    });

    if (response.ok) {
      results.push({ ...update, status: "success" });
    } else {
      const err = await response.json();
      results.push({ ...update, status: "error", reason: err.detail || response.statusText });
    }
  } catch (e) {
    results.push({ ...update, status: "error", reason: e.message });
  }
}

const skipped = updates.filter((u) => u.status === "skipped");
const succeeded = results.filter((r) => r.status === "success");
const failed = results.filter((r) => r.status === "error");

return {
  success: failed.length === 0,
  summary: {
    total: selectedRows.length,
    updated: succeeded.length,
    skipped: skipped.length,
    failed: failed.length,
  },
  details: [...succeeded, ...skipped, ...failed],
};
