/**
 * Validates listing prices against business rules and market data.
 *
 * Rules:
 *  - Price must be a positive number
 *  - Must be between €0.50 and €10,000
 *  - Warns if price is >80% below retail (scraped) price
 *  - Warns if price exceeds retail price
 *  - Validates against minimum margin thresholds
 *
 * @usage Attach to price input fields in listing forms.
 */

const price = parseFloat({{ priceInput.value }});
const retailPrice = parseFloat({{ retailPrice.value }}) || null;
const acquisitionCost = parseFloat({{ acquisitionCost.value }}) || null;
const platform = {{ platformSelect.value }} || "wallapop";

const MIN_PRICE = 0.5;
const MAX_PRICE = 10000;
const MIN_MARGIN_PCT = 5;
const MAX_DISCOUNT_PCT = 80;

const PLATFORM_FEES = {
  wallapop: 0.0,
  vinted: 0.0,
  ebay: 0.13,
  amazon: 0.15,
};

/**
 * @param {number} price
 * @param {number|null} retailPrice
 * @param {number|null} acquisitionCost
 * @param {string} platform
 * @returns {{ valid: boolean, errors: string[], warnings: string[], analysis: Object }}
 */
function validatePrice(price, retailPrice, acquisitionCost, platform) {
  const errors = [];
  const warnings = [];

  if (isNaN(price) || price == null) {
    return { valid: false, errors: ["Price is required."], warnings, analysis: {} };
  }

  if (price < MIN_PRICE) {
    errors.push(`Price must be at least €${MIN_PRICE}.`);
  }

  if (price > MAX_PRICE) {
    errors.push(`Price cannot exceed €${MAX_PRICE.toLocaleString()}.`);
  }

  const feeRate = PLATFORM_FEES[platform] || 0;
  const platformFee = price * feeRate;
  const netAfterFees = price - platformFee;

  if (retailPrice && retailPrice > 0) {
    const discountPct = ((retailPrice - price) / retailPrice) * 100;
    if (discountPct > MAX_DISCOUNT_PCT) {
      warnings.push(
        `Price is ${discountPct.toFixed(0)}% below retail (€${retailPrice}). Consider reviewing.`
      );
    }
    if (price > retailPrice * 1.1) {
      warnings.push(`Price is above retail value (€${retailPrice}). May be hard to sell.`);
    }
  }

  let marginPct = null;
  if (acquisitionCost && acquisitionCost > 0) {
    const margin = netAfterFees - acquisitionCost;
    marginPct = (margin / price) * 100;
    if (marginPct < MIN_MARGIN_PCT) {
      warnings.push(
        `Margin is only ${marginPct.toFixed(1)}% after fees. Minimum recommended: ${MIN_MARGIN_PCT}%.`
      );
    }
  }

  return {
    valid: errors.length === 0,
    errors,
    warnings,
    analysis: {
      price,
      platform_fee: Math.round(platformFee * 100) / 100,
      net_after_fees: Math.round(netAfterFees * 100) / 100,
      margin_pct: marginPct !== null ? Math.round(marginPct * 10) / 10 : null,
      retail_comparison: retailPrice
        ? Math.round(((price / retailPrice) * 100) * 10) / 10 + "% of retail"
        : null,
    },
  };
}

const result = validatePrice(price, retailPrice, acquisitionCost, platform);

return {
  ...result,
  borderColor: !result.valid ? "#ef4444" : result.warnings.length > 0 ? "#f59e0b" : "#22c55e",
  helperText: !result.valid
    ? result.errors[0]
    : result.warnings.length > 0
    ? result.warnings[0]
    : `Valid — Net €${result.analysis.net_after_fees} after fees`,
};
