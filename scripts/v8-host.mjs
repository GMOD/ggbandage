// ---
// repo: GMOD/ggbandage
// file: scripts/v8-host.mjs
// license: https://unlicense.org
// ---
//
// The web globals R's V8 lacks, and file handles that ask R for every byte,
// for a bundle that runs in V8. Import it first, so its globals exist before
// any other module runs. ggtubemap keeps a copy of this file.

globalThis.performance ??= { now: () => Date.now() }

// a bundle clones only parsed JSON, which a JSON round trip copies exactly
globalThis.structuredClone ??= value => JSON.parse(JSON.stringify(value))

// R's V8 is built without ICU, so toLocaleString groups no digits. This gives
// the en-US answer a browser gives for the counts the key and readouts print
function grouped(value) {
  const size = Math.abs(value)
  const sign = value < 0 ? '-' : ''
  const [whole, fraction] = `${+size.toFixed(3)}`.split('.')
  return size < 1e21
    ? `${sign}${whole.replace(/\B(?=(\d{3})+$)/g, ',')}${fraction ? `.${fraction}` : ''}`
    : size === Infinity
      ? `${sign}∞`
      : String(value)
}

if ((1234).toLocaleString('en-US') !== '1,234') {
  // eslint-disable-next-line no-extend-native
  Number.prototype.toLocaleString = function () {
    return grouped(Number(this))
  }
}

const BASE64 =
  'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

const NO_VALUE = 255
const BASE64_VALUES = new Uint8Array(256).fill(NO_VALUE)
for (let i = 0; i < BASE64.length; i++) {
  BASE64_VALUES[BASE64.charCodeAt(i)] = i
}

// A character outside the alphabet, such as a line break or the padding, is
// passed over
export function fromBase64(s) {
  const out = new Uint8Array((s.length * 3) >> 2)
  let length = 0
  for (let i = 0, acc = 0, bits = 0; i < s.length; i++) {
    const value = BASE64_VALUES[s.charCodeAt(i)]
    if (value !== NO_VALUE) {
      acc = (acc << 6) | value
      bits += 6
      if (bits >= 8) {
        bits -= 8
        out[length++] = (acc >> bits) & 0xff
      }
    }
  }
  return out.slice(0, length)
}

// The arguments one String.fromCharCode call is given
const DECODE_CHUNK = 8192

globalThis.TextDecoder ??= class TextDecoder {
  decode(bytes = new Uint8Array(0)) {
    const b = ArrayBuffer.isView(bytes)
      ? new Uint8Array(bytes.buffer, bytes.byteOffset, bytes.byteLength)
      : new Uint8Array(bytes)
    let out = ''
    let i = 0
    while (i < b.length) {
      // ASCII, nearly all of a walk file, goes a run at a time: a string built
      // a character at a time was close to half of a 5 Mb read
      let end = i
      while (end < b.length && b[end] < 0x80) {
        end++
      }
      for (; i < end; i += DECODE_CHUNK) {
        out += String.fromCharCode.apply(
          null,
          b.subarray(i, Math.min(i + DECODE_CHUNK, end)),
        )
      }
      i = end
      if (i < b.length) {
        const c = b[i++]
        const extra =
          c >= 0xf8 ? -1 : c >= 0xf0 ? 3 : c >= 0xe0 ? 2 : c >= 0xc0 ? 1 : 0
        if (extra < 1 || i + extra > b.length) {
          out += '�'
        } else {
          let cp = c & (0x3f >> extra)
          for (let k = 0; k < extra; k++) {
            cp = (cp << 6) | (b[i++] & 0x3f)
          }
          out += cp > 0x10ffff ? '�' : String.fromCodePoint(cp)
        }
      }
    }
    return out
  }
}

globalThis.TextEncoder ??= class TextEncoder {
  encode(text = '') {
    const out = []
    for (const ch of text) {
      const cp = ch.codePointAt(0)
      if (cp < 0x80) {
        out.push(cp)
      } else if (cp < 0x800) {
        out.push(0xc0 | (cp >> 6), 0x80 | (cp & 0x3f))
      } else if (cp < 0x10000) {
        out.push(
          0xe0 | (cp >> 12),
          0x80 | ((cp >> 6) & 0x3f),
          0x80 | (cp & 0x3f),
        )
      } else {
        out.push(
          0xf0 | (cp >> 18),
          0x80 | ((cp >> 12) & 0x3f),
          0x80 | ((cp >> 6) & 0x3f),
          0x80 | (cp & 0x3f),
        )
      }
    }
    return Uint8Array.from(out)
  }

  encodeInto(text, dest) {
    const bytes = this.encode(text)
    const written = Math.min(bytes.length, dest.length)
    dest.set(bytes.subarray(0, written))
    return { read: text.length, written }
  }
}

if (!globalThis.AbortController) {
  class AbortSignal {
    aborted = false
    reason = undefined
    listeners = []
    addEventListener(_type, fn) {
      this.listeners.push(fn)
    }
    removeEventListener(_type, fn) {
      this.listeners = this.listeners.filter(f => f !== fn)
    }
    throwIfAborted() {
      if (this.aborted) {
        throw this.reason
      }
    }
  }
  globalThis.AbortController = class AbortController {
    signal = new AbortSignal()
    abort(reason = new Error('aborted')) {
      if (!this.signal.aborted) {
        this.signal.aborted = true
        this.signal.reason = reason
        for (const fn of this.signal.listeners) {
          fn({ type: 'abort' })
        }
      }
    }
  }
}

// a bgzip reader's inlined WASM loads through fetch on a data: URL
function fetchDataUrl(url) {
  const m = /^data:[^,]*;base64,(.*)$/.exec(url)
  if (!m) {
    return Promise.reject(new Error(`V8 has no network: cannot fetch ${url}`))
  }
  const bytes = fromBase64(m[1])
  return Promise.resolve({
    ok: true,
    arrayBuffer: () => Promise.resolve(bytes.buffer),
  })
}
Object.assign(globalThis, { fetch: globalThis.fetch ?? fetchDataUrl })

// A file handle whose bytes come from `rangeFunction`, such as
// 'ggbandage:::fetch_range', called through console.r.call with the
// location, position and length, and whose size comes from `sizeFunction`,
// such as 'ggbandage:::fetch_size'; jsonlite sends the raw vector as base64
// and the size as a string
export function rangeFile(rangeFunction, sizeFunction, location) {
  const bytes = (position, length) => {
    const [value] = console.r.call(rangeFunction, [location, position, length])
    return fromBase64(value ?? '')
  }
  return {
    source: location,
    read: (length, position) => Promise.resolve(bytes(position, length)),
    readFile: options => {
      const encoding = typeof options === 'string' ? options : options?.encoding
      return Promise.resolve(
        encoding ? new TextDecoder().decode(bytes(0, -1)) : bytes(0, -1),
      )
    },
    stat: () => {
      const [size] = console.r.call(sizeFunction, [location])
      return Promise.resolve({ size: Number(size) })
    },
    close: async () => {},
  }
}
