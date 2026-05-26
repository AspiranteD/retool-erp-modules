/**
 * Exports Retool table data as a downloadable CSV file.
 * Handles special characters, UTF-8 BOM for Excel compatibility, and date formatting.
 *
 * @usage Trigger from a button component: {{ csvExport.trigger() }}
 */

const data = {{ table.data }};
const filename = {{ exportFilename.value }} || "export";
const columnsToExport = {{ exportColumns.value }} || null;

/**
 * @param {*} value  Cell value to sanitize
 * @returns {string} CSV-safe string
 */
function sanitizeCell(value) {
  if (value == null) return "";
  const str = String(value);
  if (str.includes(",") || str.includes('"') || str.includes("\n")) {
    return '"' + str.replace(/"/g, '""') + '"';
  }
  return str;
}

/**
 * @param {Array<Object>} rows
 * @param {string[]|null} columns  Specific columns to include, or null for all
 * @returns {string} CSV content with BOM
 */
function buildCsv(rows, columns) {
  if (!rows || rows.length === 0) return "";

  const cols = columns || Object.keys(rows[0]).filter((k) => !k.startsWith("_"));

  const header = cols.map(sanitizeCell).join(",");
  const body = rows
    .map((row) => cols.map((col) => sanitizeCell(row[col])).join(","))
    .join("\n");

  return "\uFEFF" + header + "\n" + body;
}

const csv = buildCsv(data, columnsToExport);

const timestamp = new Date().toISOString().slice(0, 10);
const fullFilename = `${filename}_${timestamp}.csv`;

const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
const url = URL.createObjectURL(blob);
const link = document.createElement("a");
link.href = url;
link.download = fullFilename;
link.click();
URL.revokeObjectURL(url);

return { success: true, filename: fullFilename, rows: data.length };
