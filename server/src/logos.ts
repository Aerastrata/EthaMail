import { lookup as dnsLookup } from "node:dns";
import https from "node:https";
import net from "node:net";
import zlib from "node:zlib";

/**
 * Sender logos: the icon a company's own website publishes (apple-touch-icon,
 * <link rel="icon">, favicon.ico), fetched by the server so the reader's
 * device never contacts the sender's site and no third-party logo service
 * learns who mails them.
 *
 * The domain comes from an email's From header, i.e. from anyone, so every
 * connection is checked: https only, public internet addresses only (checked
 * on the address actually connected to, and again on every redirect), small
 * images only, short timeouts.
 */

export interface Logo {
  type: string;
  data: Buffer;
}

/** Free and personal mail providers: their users are people, not brands. */
const PERSONAL = new Set([
  "gmail.com", "googlemail.com", "outlook.com", "hotmail.com", "live.com", "msn.com",
  "outlook.com.au", "hotmail.com.au", "live.com.au", "yahoo.com", "yahoo.com.au",
  "ymail.com", "rocketmail.com", "icloud.com", "me.com", "mac.com", "proton.me",
  "protonmail.com", "protonmail.ch", "pm.me", "aol.com", "gmx.com", "gmx.net",
  "gmx.de", "mail.com", "zoho.com", "zohomail.com", "yandex.com", "yandex.ru",
  "fastmail.com", "fastmail.fm", "tutanota.com", "tuta.io", "tuta.com", "hey.com",
  "bigpond.com", "bigpond.net.au", "optusnet.com.au", "iinet.net.au", "tpg.com.au",
  "internode.on.net", "comcast.net", "verizon.net", "att.net", "btinternet.com",
  "web.de", "qq.com", "163.com", "naver.com", "mail.ru", "posteo.de", "mailbox.org",
  "disroot.org", "duck.com", "skiff.com", "ethamail.com",
]);

/** Second-level public suffixes: amazon.com.au, bbc.co.uk… */
const SECOND_LEVEL = new Set([
  "com", "net", "org", "edu", "gov", "co", "ac", "asn", "id", "or", "ne", "go",
]);

/** The organisation's domain for a sender's mail host (accounts.google.com → google.com). */
export function brandDomain(host: string): string | null {
  const h = host.trim().toLowerCase().replace(/\.$/, "");
  if (!/^[a-z0-9.-]+$/.test(h) || !h.includes(".") || net.isIP(h)) return null;
  const labels = h.split(".").filter(Boolean);
  if (labels.length < 2 || labels.some((l) => l.length > 63)) return null;
  const tld = labels[labels.length - 1];
  const second = labels[labels.length - 2];
  const take = tld.length === 2 && SECOND_LEVEL.has(second) && labels.length >= 3 ? 3 : 2;
  const domain = labels.slice(-take).join(".");
  if (PERSONAL.has(domain) || PERSONAL.has(h)) return null;
  return domain;
}

// --- safe fetching -----------------------------------------------------------

const blocked = new net.BlockList();
for (const [addr, prefix] of [
  ["0.0.0.0", 8], ["10.0.0.0", 8], ["100.64.0.0", 10], ["127.0.0.0", 8],
  ["169.254.0.0", 16], ["172.16.0.0", 12], ["192.0.0.0", 24], ["192.0.2.0", 24],
  ["192.168.0.0", 16], ["198.18.0.0", 15], ["198.51.100.0", 24], ["203.0.113.0", 24],
  ["224.0.0.0", 4], ["240.0.0.0", 4],
] as const) blocked.addSubnet(addr, prefix, "ipv4");
for (const [addr, prefix] of [
  ["::", 128], ["::1", 128], ["fc00::", 7], ["fe80::", 10], ["ff00::", 8],
  ["64:ff9b::", 96], ["2001:db8::", 32],
] as const) blocked.addSubnet(addr, prefix, "ipv6");

function isPublic(ip: string): boolean {
  const v4mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(ip);
  if (v4mapped) return !blocked.check(v4mapped[1], "ipv4");
  const family = net.isIP(ip);
  if (family === 4) return !blocked.check(ip, "ipv4");
  if (family === 6) return !blocked.check(ip, "ipv6");
  return false;
}

/** DNS lookup that refuses private, loopback and other non-public addresses. */
const safeLookup: net.LookupFunction = (hostname, options, callback) => {
  dnsLookup(hostname, { ...options, all: true }, (err, addresses) => {
    if (err) return (callback as any)(err);
    const list = (addresses as unknown as { address: string; family: number }[]) || [];
    const ok = list.filter((a) => isPublic(a.address));
    if (ok.length === 0) {
      return (callback as any)(new Error("blocked address"));
    }
    if ((options as { all?: boolean }).all) return (callback as any)(null, ok);
    (callback as any)(null, ok[0].address, ok[0].family);
  });
};

const UA = "Mozilla/5.0 (compatible; EthaMail logo fetcher)";

interface Fetched {
  status: number;
  type: string;
  body: Buffer;
  url: string;
}

function get(url: string, maxBytes: number, redirects = 3): Promise<Fetched | null> {
  return new Promise((resolve) => {
    let u: URL;
    try {
      u = new URL(url);
    } catch {
      return resolve(null);
    }
    if (u.protocol !== "https:" || (u.port && u.port !== "443") || u.username) {
      return resolve(null);
    }
    const req = https.get(
      u,
      {
        lookup: safeLookup,
        timeout: 4000,
        headers: { "user-agent": UA, accept: "image/*,text/html;q=0.8,*/*;q=0.5" },
      },
      (res) => {
        const status = res.statusCode || 0;
        if (status >= 300 && status < 400 && res.headers.location) {
          res.resume();
          if (redirects <= 0) return resolve(null);
          let next: string;
          try {
            next = new URL(res.headers.location, u).toString();
          } catch {
            return resolve(null);
          }
          return resolve(get(next, maxBytes, redirects - 1));
        }
        const chunks: Buffer[] = [];
        let size = 0;
        res.on("data", (c: Buffer) => {
          size += c.length;
          if (size > maxBytes) {
            req.destroy();
            resolve(null);
          } else chunks.push(c);
        });
        res.on("end", () =>
          resolve({
            status,
            type: String(res.headers["content-type"] || "").split(";")[0].trim().toLowerCase(),
            body: Buffer.concat(chunks),
            url: u.toString(),
          }),
        );
        res.on("error", () => resolve(null));
      },
    );
    req.on("timeout", () => req.destroy());
    req.on("error", () => resolve(null));
  });
}

/** A real, decodable raster image (PNG, JPEG, GIF, WebP or ICO). */
function imageType(b: Buffer): string | null {
  if (b.length < 12) return null;
  if (b[0] === 0x89 && b.toString("ascii", 1, 4) === "PNG") return "image/png";
  if (b[0] === 0xff && b[1] === 0xd8) return "image/jpeg";
  if (b.toString("ascii", 0, 3) === "GIF") return "image/gif";
  if (b.toString("ascii", 0, 4) === "RIFF" && b.toString("ascii", 8, 12) === "WEBP") {
    return "image/webp";
  }
  if (b[0] === 0 && b[1] === 0 && b[2] === 1 && b[3] === 0) return "image/x-icon";
  return null;
}

function png(width: number, height: number, rgba: Buffer): Buffer {
  const chunk = (type: string, data: Buffer) => {
    const len = Buffer.alloc(4);
    len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(type, "ascii"), data]);
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(zlib.crc32(td) >>> 0);
    return Buffer.concat([len, td, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) {
    rgba.copy(raw, y * (width * 4 + 1) + 1, y * width * 4, (y + 1) * width * 4);
  }
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", ihdr),
    chunk("IDAT", zlib.deflateSync(raw)),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

/**
 * The largest image in a .ico file, as PNG (not every renderer decodes ICO).
 * Entries are either embedded PNGs or 24/32-bit bitmaps; others are skipped.
 */
function icoToPng(ico: Buffer): Buffer | null {
  if (ico.length < 6) return null;
  const count = ico.readUInt16LE(4);
  const entries: { size: number; offset: number; length: number }[] = [];
  for (let i = 0; i < count && 6 + i * 16 + 16 <= ico.length; i++) {
    const e = 6 + i * 16;
    entries.push({
      size: ico[e] || 256,
      length: ico.readUInt32LE(e + 8),
      offset: ico.readUInt32LE(e + 12),
    });
  }
  entries.sort((a, b) => b.size - a.size);
  for (const { offset, length } of entries) {
    if (offset + length > ico.length || length < 40) continue;
    const img = ico.subarray(offset, offset + length);
    if (img[0] === 0x89 && img.toString("ascii", 1, 4) === "PNG") return Buffer.from(img);
    const headerSize = img.readUInt32LE(0);
    const w = img.readInt32LE(4);
    const h = Math.abs(img.readInt32LE(8)) / 2;
    const bpp = img.readUInt16LE(14);
    const compression = img.readUInt32LE(16);
    if (compression !== 0 || (bpp !== 32 && bpp !== 24) || w <= 0 || w > 256 || h <= 0 || h > 256) {
      continue;
    }
    const stride = Math.ceil((w * bpp) / 32) * 4;
    const maskStride = Math.ceil(w / 32) * 4;
    const pixels = headerSize;
    const mask = pixels + stride * h;
    if (mask + (bpp === 24 ? maskStride * h : 0) > img.length) continue;
    const out = Buffer.alloc(w * h * 4);
    for (let y = 0; y < h; y++) {
      const row = pixels + (h - 1 - y) * stride; // bitmaps are bottom-up
      for (let x = 0; x < w; x++) {
        const p = row + x * (bpp / 8);
        const o = (y * w + x) * 4;
        out[o] = img[p + 2];
        out[o + 1] = img[p + 1];
        out[o + 2] = img[p];
        if (bpp === 32) {
          out[o + 3] = img[p + 3];
        } else {
          const m = img[mask + (h - 1 - y) * maskStride + (x >> 3)];
          out[o + 3] = (m >> (7 - (x & 7))) & 1 ? 0 : 255;
        }
      }
    }
    // Some 32-bit icons leave alpha at 0 and rely on the AND mask.
    if (bpp === 32 && !out.some((_, i) => i % 4 === 3 && out[i] !== 0)) {
      for (let i = 3; i < out.length; i += 4) out[i] = 255;
    }
    return png(w, h, out);
  }
  return null;
}

async function image(url: string): Promise<Logo | null> {
  const r = await get(url, 300 * 1024);
  if (!r || r.status !== 200) return null;
  const type = imageType(r.body);
  if (type === "image/x-icon") {
    const converted = icoToPng(r.body);
    return converted ? { type: "image/png", data: converted } : null;
  }
  return type ? { type, data: r.body } : null;
}

/** Icon links in a page's <head>, best first. */
function iconLinks(html: string, base: string): string[] {
  const found: { href: string; score: number }[] = [];
  for (const tag of html.match(/<link\b[^>]*>/gi) || []) {
    const rel = /\brel\s*=\s*["']?([^"'>]+)/i.exec(tag)?.[1]?.toLowerCase() || "";
    if (!rel.includes("icon")) continue;
    const href = /\bhref\s*=\s*["']([^"']+)["']/i.exec(tag)?.[1];
    if (!href || /\.svg(\?|$)/i.test(href) || /image\/svg/i.test(tag)) continue;
    const sizes = /\bsizes\s*=\s*["']?(\d+)x\d+/i.exec(tag);
    let score = sizes ? Math.min(parseInt(sizes[1], 10), 256) : 32;
    if (rel.includes("apple-touch-icon")) score += 300;
    try {
      found.push({ href: new URL(href.replace(/&amp;/g, "&"), base).toString(), score });
    } catch {
      /* skip */
    }
  }
  return found.sort((a, b) => b.score - a.score).map((f) => f.href);
}

async function discover(domain: string): Promise<Logo | null> {
  for (const host of [domain, `www.${domain}`]) {
    const touch = await image(`https://${host}/apple-touch-icon.png`);
    if (touch) return touch;
    const page = await get(`https://${host}/`, 512 * 1024);
    if (page && page.status === 200 && page.type.includes("html")) {
      const html = page.body.toString("utf8");
      for (const href of iconLinks(html, page.url).slice(0, 3)) {
        const logo = await image(href);
        if (logo) return logo;
      }
    }
    const ico = await image(`https://${host}/favicon.ico`);
    if (ico) return ico;
  }
  return null;
}

// --- cache -------------------------------------------------------------------

const HIT_MS = 7 * 24 * 3600 * 1000;
const MISS_MS = 24 * 3600 * 1000;
const MAX = 3000;
const cache = new Map<string, { logo: Logo | null; until: number }>();
const pending = new Map<string, Promise<Logo | null>>();

export async function logoFor(domain: string): Promise<Logo | null> {
  const hit = cache.get(domain);
  if (hit && hit.until > Date.now()) return hit.logo;
  let p = pending.get(domain);
  if (!p) {
    p = discover(domain)
      .catch(() => null)
      .then((logo) => {
        if (cache.size >= MAX) cache.delete(cache.keys().next().value as string);
        cache.set(domain, { logo, until: Date.now() + (logo ? HIT_MS : MISS_MS) });
        return logo;
      })
      .finally(() => pending.delete(domain));
    pending.set(domain, p);
  }
  return p;
}
