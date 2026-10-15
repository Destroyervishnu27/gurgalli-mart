// Made-up catalogue for development and demos: categories, products with
// pricing, home banners, and checkout fees. Every document carries
// `sample: true` so it can be found and removed once real data exists.
//
// Product images are left empty on purpose; the apps show a placeholder.

export interface SampleCategory {
  id: string;
  name: string;
  parentId: string | null;
}

export interface SampleProduct {
  id: string;
  product: Record<string, unknown>;
  pricing: Record<string, unknown>;
}

const slug = (text: string): string =>
  text
    .toLowerCase()
    .replace(/&/g, "and")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");

// [name, pack size, MRP, discount ("15%" or a fixed rupee amount), options]
type Row = [
  string,
  string,
  number,
  string | number,
  {featured?: boolean; stock?: number; description?: string}?,
];

const tree: Array<{
  name: string;
  subs: Array<{name: string; minQty: number; rows: Row[]}>;
}> = [
  {
    name: "Grocery & Staples",
    subs: [
      {
        name: "Atta & Flours",
        minQty: 6,
        rows: [
          ["Whole Wheat Atta", "5 kg", 250, "15%", {featured: true}],
          ["Multigrain Atta", "5 kg", 320, "10%"],
          ["Besan (Gram Flour)", "1 kg", 110, 8],
          ["Maida", "1 kg", 52, 0],
        ],
      },
      {
        name: "Rice",
        minQty: 6,
        rows: [
          ["Basmati Rice", "5 kg", 650, "12%", {featured: true}],
          ["Sona Masoori Rice", "5 kg", 420, "8%"],
          ["Poha (Flattened Rice)", "500 g", 48, 0],
        ],
      },
      {
        name: "Dals & Pulses",
        minQty: 10,
        rows: [
          ["Toor Dal", "1 kg", 180, 15],
          ["Moong Dal", "1 kg", 160, "10%"],
          ["Chana Dal", "1 kg", 110, 0],
          ["Rajma", "500 g", 95, "5%"],
        ],
      },
      {
        name: "Oil & Ghee",
        minQty: 12,
        rows: [
          ["Mustard Oil", "1 L", 185, "6%"],
          ["Sunflower Oil", "1 L", 165, 10, {featured: true}],
          ["Cow Ghee", "500 ml", 360, "8%"],
        ],
      },
    ],
  },
  {
    name: "Fresh Fruits & Vegetables",
    subs: [
      {
        name: "Fresh Vegetables",
        minQty: 20,
        rows: [
          ["Tomato", "1 kg", 40, "10%"],
          ["Onion", "1 kg", 35, 0],
          ["Potato", "1 kg", 30, 0],
          ["Green Chilli", "100 g", 12, 0, {stock: 0}],
        ],
      },
      {
        name: "Fresh Fruits",
        minQty: 10,
        rows: [
          ["Banana", "1 dozen", 60, "10%", {featured: true}],
          ["Apple", "1 kg", 180, "15%"],
          ["Pomegranate", "1 kg", 160, 0],
        ],
      },
      {
        name: "Herbs & Seasonings",
        minQty: 20,
        rows: [
          ["Coriander Leaves", "100 g", 15, 0],
          ["Ginger", "250 g", 40, 5],
          ["Garlic", "250 g", 55, 0],
        ],
      },
    ],
  },
  {
    name: "Packaged Food",
    subs: [
      {
        name: "Biscuits & Snacks",
        minQty: 24,
        rows: [
          ["Glucose Biscuits", "800 g", 100, "10%"],
          ["Salted Potato Chips", "90 g", 30, 0],
          ["Namkeen Mixture", "400 g", 110, 10, {featured: true}],
        ],
      },
      {
        name: "Tea & Coffee",
        minQty: 12,
        rows: [
          ["Assam Tea", "500 g", 290, "12%"],
          ["Instant Coffee", "100 g", 320, "5%"],
          ["Green Tea Bags", "25 bags", 170, 0],
        ],
      },
      {
        name: "Noodles & Pasta",
        minQty: 24,
        rows: [
          ["Instant Noodles", "Pack of 6", 84, 6],
          ["Penne Pasta", "500 g", 95, "10%"],
        ],
      },
    ],
  },
  {
    name: "Home & Kitchen",
    subs: [
      {
        name: "Cleaning Supplies",
        minQty: 12,
        rows: [
          ["Dishwash Liquid", "750 ml", 199, "20%", {featured: true}],
          ["Floor Cleaner", "1 L", 210, "10%"],
          ["Toilet Cleaner", "500 ml", 105, 0],
        ],
      },
      {
        name: "Laundry",
        minQty: 6,
        rows: [
          ["Detergent Powder", "2 kg", 330, "15%"],
          ["Fabric Conditioner", "860 ml", 235, 20],
        ],
      },
    ],
  },
  {
    name: "Personal & Baby Care",
    subs: [
      {
        name: "Bath & Body",
        minQty: 24,
        rows: [
          ["Bathing Soap", "Pack of 4", 180, "15%", {featured: true}],
          ["Shampoo", "340 ml", 250, "15%"],
          ["Hand Wash", "200 ml", 99, 10],
        ],
      },
      {
        name: "Oral Care",
        minQty: 24,
        rows: [
          ["Toothpaste", "200 g", 145, 0],
          ["Toothbrush", "Pack of 2", 60, 0],
        ],
      },
      {
        name: "Baby Care",
        minQty: 6,
        rows: [
          ["Baby Diapers (Medium)", "42 pcs", 699, "20%"],
          ["Baby Wipes", "72 pcs", 80, "5%"],
        ],
      },
    ],
  },
];

export const sampleCategories: SampleCategory[] = [];
export const sampleProducts: SampleProduct[] = [];

for (const top of tree) {
  const topId = slug(top.name);
  sampleCategories.push({id: topId, name: top.name, parentId: null});
  for (const sub of top.subs) {
    const subId = slug(sub.name);
    sampleCategories.push({id: subId, name: sub.name, parentId: topId});
    for (const [name, packSize, mrp, discount, options = {}] of sub.rows) {
      const percent = typeof discount === "string";
      sampleProducts.push({
        id: slug(`${name} ${packSize}`),
        product: {
          name,
          description:
            options.description ??
            `${name}, ${packSize}. Sample product for testing Gurgalli Mart.`,
          images: [],
          category: topId,
          subCategory: subId,
          packSize,
          stock: options.stock ?? 50,
          isFeatured: options.featured === true,
          sample: true,
        },
        pricing: {
          purchasePrice: Math.round(mrp * 0.7),
          mrp,
          discountType: percent ? "percent" : "fixed",
          discountValue: percent ? parseFloat(discount) : discount,
          wholesalePrice: Math.round(mrp * 0.8),
          wholesaleMinQty: sub.minQty,
          sample: true,
        },
      });
    }
  }
}

export const sampleBanners = [
  {
    id: "fast-delivery",
    title: "Groceries in minutes",
    subtitle: "Delivered fast from your nearest store",
    imageUrl: null,
    order: 1,
    active: true,
    sample: true,
  },
  {
    id: "staples-offer",
    title: "Up to 15% off staples",
    subtitle: "Atta, rice, dals and more",
    imageUrl: null,
    order: 2,
    active: true,
    sample: true,
  },
];

/**
 * Sample fees and store hours. Replace with the business's real charges and
 * opening hours before launch.
 */
export const sampleCheckoutSettings = {
  deliveryFee: 20,
  handlingFee: 0,
  // Delivery and pickup slots: 8 AM to 10 PM, two hours each.
  slotStartHour: 8,
  slotEndHour: 22,
  slotHours: 2,
  sample: true,
};

/** Sample coupons. They have no end date so they keep working for testing. */
export const sampleCoupons = [
  {
    id: "welcome50",
    code: "WELCOME50",
    description: "₹50 off orders above ₹300",
    type: "fixed",
    value: 50,
    minOrderValue: 300,
    usageLimit: null,
    usedCount: 0,
    validFrom: null,
    validTo: null,
    active: true,
    sample: true,
  },
  {
    id: "save10",
    code: "SAVE10",
    description: "10% off your order",
    type: "percent",
    value: 10,
    minOrderValue: 0,
    usageLimit: null,
    usedCount: 0,
    validFrom: null,
    validTo: null,
    active: true,
    sample: true,
  },
];

/** Shown as chips on the search screen: settings/search. */
export const sampleSearchSettings = {
  trending: ["Atta", "Rice", "Tea", "Soap"],
  sample: true,
};
