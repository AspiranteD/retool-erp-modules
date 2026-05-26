/**
 * Calculates profit margins accounting for platform fees, shipping, and acquisition cost.
 * Used in the Sales Analysis dashboard.
 *
 * Platform fee rates:
 *  - Wallapop: 0% (seller pays nothing; buyer pays service fee)
 *  - eBay: ~13% (final value fee + payment processing)
 *  - Vinted: 0% (buyer pays protection fee)
 *
 * @usage Attach to salesQuery results; outputs enriched rows with margin fields.
 */

const data = {{ salesQuery.data }};

const PLATFORM_FEES = {
  wallapop: 0.0,
  vinted: 0.0,
  ebay: 0.13,
  amazon: 0.15,
};

const SHIPPING_MARKUP = 0;

return data.map((row) => {
  const salePrice = parseFloat(row.final_price) || 0;
  const shippingCost = parseFloat(row.shipping_cost) || 0;
  const acquisitionCost = parseFloat(row.acquisition_cost) || 0;
  const shippingLabelCost = parseFloat(row.shipping_label_cost) || 0;

  const feeRate = PLATFORM_FEES[row.platform] || 0;
  const platformFee = salePrice * feeRate;

  const totalCosts = acquisitionCost + shippingLabelCost + platformFee;
  const grossMargin = salePrice - totalCosts;
  const marginPct = salePrice > 0 ? (grossMargin / salePrice) * 100 : 0;

  const roi =
    acquisitionCost > 0
      ? ((grossMargin / acquisitionCost) * 100)
      : null;

  return {
    ...row,
    platform_fee: Math.round(platformFee * 100) / 100,
    total_costs: Math.round(totalCosts * 100) / 100,
    margin: Math.round(grossMargin * 100) / 100,
    margin_pct: Math.round(marginPct * 10) / 10,
    roi_pct: roi !== null ? Math.round(roi * 10) / 10 : null,
    margin_color:
      marginPct > 30
        ? "#22c55e"
        : marginPct > 10
        ? "#f59e0b"
        : "#ef4444",
    margin_label:
      marginPct > 30
        ? "High"
        : marginPct > 10
        ? "Medium"
        : "Low",
  };
});
