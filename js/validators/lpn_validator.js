/**
 * Validates LPN (License Plate Number) format for physical items.
 *
 * Expected format: "LPN" prefix + 6-10 alphanumeric characters.
 * Examples: LPN001234, LPNA2Z001, LPN12345678
 *
 * @usage Attach to form input validation in Retool.
 */

const input = {{ lpnInput.value }};

const LPN_PATTERN = /^LPN[A-Z0-9]{6,10}$/i;
const RESERVED_PREFIXES = ["LPNTEST", "LPNDEMO", "LPNXXX"];

/**
 * @param {string} lpn
 * @returns {{ valid: boolean, error: string|null, normalized: string|null }}
 */
function validateLpn(lpn) {
  if (!lpn || typeof lpn !== "string") {
    return { valid: false, error: "LPN is required.", normalized: null };
  }

  const normalized = lpn.trim().toUpperCase();

  if (!normalized.startsWith("LPN")) {
    return { valid: false, error: 'LPN must start with "LPN" prefix.', normalized };
  }

  if (!LPN_PATTERN.test(normalized)) {
    return {
      valid: false,
      error: "LPN must be 9-13 characters: LPN + 6-10 alphanumeric characters.",
      normalized,
    };
  }

  if (RESERVED_PREFIXES.some((prefix) => normalized.startsWith(prefix))) {
    return { valid: false, error: "This LPN prefix is reserved for testing.", normalized };
  }

  return { valid: true, error: null, normalized };
}

const result = validateLpn(input);

return {
  ...result,
  borderColor: result.valid ? "#22c55e" : "#ef4444",
  helperText: result.valid ? "Valid LPN format" : result.error,
};
