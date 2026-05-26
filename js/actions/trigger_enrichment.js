/**
 * Triggers AI enrichment for selected items.
 * Sends items to the enrichment API which generates descriptions, categories, and suggested prices.
 *
 * @usage Triggered from the Enrichment Pipeline module for items missing AI data.
 */

const selectedItems = {{ enrichmentTable.selectedRows }};
const enrichmentTypes = {{ enrichmentTypes.value }} || ["description", "category", "suggested_price"];
const batchSize = parseInt({{ batchSizeInput.value }}) || 10;
const API_BASE = {{ retoolContext.apiBaseUrl }};

if (!selectedItems || selectedItems.length === 0) {
  return { success: false, error: "No items selected for enrichment." };
}

/**
 * Processes items in batches to avoid overwhelming the AI API.
 * @param {Object[]} items
 * @param {number} size
 * @returns {Object[][]}
 */
function chunk(items, size) {
  const batches = [];
  for (let i = 0; i < items.length; i += size) {
    batches.push(items.slice(i, i + size));
  }
  return batches;
}

const batches = chunk(selectedItems, batchSize);
const allResults = [];

for (let batchIdx = 0; batchIdx < batches.length; batchIdx++) {
  const batch = batches[batchIdx];

  const payload = {
    items: batch.map((item) => ({
      lpn: item.lpn,
      asin: item.asin,
      amazon_description: item.amazon_description,
      condition: item.condition,
      scraped_price: item.scraped_price,
    })),
    enrichment_types: enrichmentTypes,
  };

  try {
    const response = await fetch(`${API_BASE}/api/enrichment/batch`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });

    if (response.ok) {
      const result = await response.json();
      allResults.push(
        ...result.results.map((r) => ({
          ...r,
          batch_number: batchIdx + 1,
          status: "queued",
        }))
      );
    } else {
      const err = await response.json();
      allResults.push(
        ...batch.map((item) => ({
          lpn: item.lpn,
          batch_number: batchIdx + 1,
          status: "error",
          reason: err.detail || response.statusText,
        }))
      );
    }
  } catch (e) {
    allResults.push(
      ...batch.map((item) => ({
        lpn: item.lpn,
        batch_number: batchIdx + 1,
        status: "error",
        reason: e.message,
      }))
    );
  }
}

const queued = allResults.filter((r) => r.status === "queued");
const errors = allResults.filter((r) => r.status === "error");

return {
  success: errors.length === 0,
  message: `${queued.length} item(s) queued for enrichment across ${batches.length} batch(es).` +
    (errors.length > 0 ? ` ${errors.length} failed.` : ""),
  summary: {
    total: selectedItems.length,
    queued: queued.length,
    failed: errors.length,
    batches_sent: batches.length,
    enrichment_types: enrichmentTypes,
  },
  results: allResults,
};
