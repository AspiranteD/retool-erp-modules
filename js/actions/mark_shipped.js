/**
 * Marks selected orders as shipped with tracking information.
 * Updates order status in the database and triggers buyer notification.
 *
 * @usage Triggered from the Shipping Queue module after printing labels.
 */

const selectedOrders = {{ shippingTable.selectedRows }};
const trackingNumbers = {{ trackingInput.value }}; // comma-separated or single
const shippingMethod = {{ shippingMethodSelect.value }} || "correos";
const API_BASE = {{ retoolContext.apiBaseUrl }};

if (!selectedOrders || selectedOrders.length === 0) {
  return { success: false, error: "No orders selected." };
}

const trackingList = typeof trackingNumbers === "string"
  ? trackingNumbers.split(",").map((t) => t.trim()).filter(Boolean)
  : [];

const hasMultipleTracking = trackingList.length === selectedOrders.length;

const results = [];

for (let i = 0; i < selectedOrders.length; i++) {
  const order = selectedOrders[i];
  const tracking = hasMultipleTracking
    ? trackingList[i]
    : trackingList[0] || null;

  try {
    const response = await fetch(`${API_BASE}/api/orders/${order.order_id}/ship`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        tracking_number: tracking,
        shipping_method: shippingMethod,
        shipped_at: new Date().toISOString(),
      }),
    });

    if (response.ok) {
      results.push({
        order_id: order.order_id,
        lpn: order.lpn,
        buyer: order.buyer_username,
        tracking,
        status: "shipped",
      });
    } else {
      const err = await response.json();
      results.push({
        order_id: order.order_id,
        status: "error",
        reason: err.detail || response.statusText,
      });
    }
  } catch (e) {
    results.push({
      order_id: order.order_id,
      status: "error",
      reason: e.message,
    });
  }
}

const shipped = results.filter((r) => r.status === "shipped");
const errors = results.filter((r) => r.status === "error");

return {
  success: errors.length === 0,
  message: `${shipped.length} order(s) marked as shipped.` +
    (errors.length > 0 ? ` ${errors.length} failed.` : ""),
  shipped,
  errors,
};
