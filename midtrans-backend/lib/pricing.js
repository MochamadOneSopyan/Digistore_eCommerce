// Aturan harga dan ongkir. Harus sama dengan ProductModel dan ShippingService
// di aplikasi Flutter.

/** Nilai satu poin game dalam rupiah; sama dengan PointsWallet di aplikasi. */
const RUPIAH_PER_POINT = 1;

const ORIGIN = { lat: -6.175392, lng: 106.827153 };

const COURIERS = {
  JNE_REG: { base: 12000, perKm: 500, max: 85000 },
  JNE_YES: { base: 22000, perKm: 800, max: 130000 },
  JNT_EXP: { base: 13000, perKm: 500, max: 85000 },
  SCP_REG: { base: 11000, perKm: 450, max: 80000 },
  SAME_DAY: { base: 20000, perKm: 1000, max: 150000 },
  PICKUP: { base: 0, perKm: 0, max: 0 },
};

function tierPrice(capacity, isLaptop) {
  const cap = capacity.toUpperCase().replace(/ /g, '');
  const tiers = isLaptop
    ? [['2TB', 13000000], ['1TB', 7000000], ['512GB', 3000000]]
    : [['2TB', 15000000], ['1TB', 9000000], ['512GB', 5000000], ['256GB', 2000000]];
  const found = tiers.find(([name]) => cap.includes(name));
  return found ? found[1] : 0;
}

function capacityOffsets(product) {
  const stored = product.capacityPriceOffsets;
  if (stored && Object.keys(stored).length > 0) return stored;

  const category = String(product.category || 'Smartphone').toLowerCase();
  const isLaptop = category.includes('laptop');
  const capacities =
    Array.isArray(product.capacities) && product.capacities.length > 0
      ? product.capacities.map(String)
      : isLaptop
        ? ['256 GB', '512 GB', '1 TB']
        : ['128 GB', '256 GB', '512 GB'];
  const base = tierPrice(capacities[0], isLaptop);
  return Object.fromEntries(
    capacities.map((c) => [c, tierPrice(c, isLaptop) - base])
  );
}

function unitPrice(product, variantLabel) {
  const effective = Math.trunc(Number(product.discountPrice ?? product.price ?? 0));
  const offsets = capacityOffsets(product);
  const capacity = String(variantLabel || '')
    .split(' • ')
    .reverse()
    .find((part) => Object.hasOwn(offsets, part));
  return effective + (capacity ? Math.trunc(Number(offsets[capacity]) || 0) : 0);
}

function shippingCost(courierCode, lat, lng) {
  const courier = COURIERS[courierCode];
  if (!courier) return null;
  if (courier.max === 0) return 0;
  if (typeof lat !== 'number' || typeof lng !== 'number') return courier.base;

  const rad = (d) => d * (Math.PI / 180);
  const dLat = rad(lat - ORIGIN.lat);
  const dLng = rad(lng - ORIGIN.lng);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(ORIGIN.lat)) * Math.cos(rad(lat)) * Math.sin(dLng / 2) ** 2;
  const km = 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  const rounded = Math.floor((courier.base + Math.round(km * courier.perKm) + 500) / 1000) * 1000;
  return Math.min(Math.max(rounded, courier.base), courier.max);
}

/** Potongan poin sebuah pesanan, atau null jika datanya tidak masuk akal. */
function pointsDiscount(order) {
  const used = order.pointsUsed ?? 0;
  const discount = order.pointsDiscount ?? 0;
  if (!Number.isInteger(used) || used < 0 || discount !== used * RUPIAH_PER_POINT) {
    return null;
  }
  return discount;
}

module.exports = { unitPrice, shippingCost, pointsDiscount };
