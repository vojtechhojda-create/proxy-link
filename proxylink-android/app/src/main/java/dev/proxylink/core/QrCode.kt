package dev.proxylink.core

// a small QR code maker for one fixed size: version 5, error correction L, byte mode, up to 106 bytes. it exists only to show the
// ticket of an image offer as a QR code (the scanner of the app reads it), so no library is needed. the algorithm follows the QR
// standard; the same steps were checked in a python copy against a decoder (all 8 masks), this Kotlin port itself is not built or run yet
object QrCode {
    const val SIZE = 37
    const val MAX_BYTES = 106
    private const val DATA_CW = 108
    private const val EC_CW = 26

    // dark = true. returns SIZE x SIZE modules, [row][column], null when the text is too long
    fun encode(text: String): Array<BooleanArray>? {
        val data = text.toByteArray(Charsets.UTF_8)
        if (data.size > MAX_BYTES) return null
        val bits = ArrayList<Int>()
        fun put(v: Int, n: Int) { for (i in n - 1 downTo 0) bits.add((v shr i) and 1) }
        put(0b0100, 4); put(data.size, 8)
        data.forEach { put(it.toInt() and 0xFF, 8) }
        put(0, minOf(4, DATA_CW * 8 - bits.size))
        while (bits.size % 8 != 0) bits.add(0)
        val cw = ArrayList<Int>()
        for (i in bits.indices step 8) { var b = 0; for (k in 0 until 8) b = (b shl 1) or bits[i + k]; cw.add(b) }
        var pad = 0xEC
        while (cw.size < DATA_CW) { cw.add(pad); pad = pad xor 0xEC xor 0x11 }
        cw.addAll(remainder(cw, divisor(EC_CW)))

        val modules = Array(SIZE) { BooleanArray(SIZE) }
        val func = Array(SIZE) { BooleanArray(SIZE) }
        fun setF(x: Int, y: Int, dark: Boolean) { modules[y][x] = dark; func[y][x] = true }
        for (i in 0 until SIZE) { setF(6, i, i % 2 == 0); setF(i, 6, i % 2 == 0) }
        fun finder(cx: Int, cy: Int) {
            for (dy in -4..4) for (dx in -4..4) {
                val d = maxOf(Math.abs(dx), Math.abs(dy)); val x = cx + dx; val y = cy + dy
                if (x in 0 until SIZE && y in 0 until SIZE) setF(x, y, d != 2 && d != 4)
            }
        }
        finder(3, 3); finder(SIZE - 4, 3); finder(3, SIZE - 4)
        for (dy in -2..2) for (dx in -2..2) setF(30 + dx, 30 + dy, maxOf(Math.abs(dx), Math.abs(dy)) != 1)   // the one alignment pattern of version 5

        fun format(mask: Int) {
            val d = (1 shl 3) or mask                  // level L = 01, then the mask number
            var rem = d
            repeat(10) { rem = (rem shl 1) xor ((rem shr 9) * 0x537) }
            val f = ((d shl 10) or rem) xor 0x5412
            fun gb(i: Int) = ((f shr i) and 1) != 0
            for (i in 0..5) setF(8, i, gb(i))
            setF(8, 7, gb(6)); setF(8, 8, gb(7)); setF(7, 8, gb(8))
            for (i in 9..14) setF(14 - i, 8, gb(i))
            for (i in 0..7) setF(SIZE - 1 - i, 8, gb(i))
            for (i in 8..14) setF(8, SIZE - 15 + i, gb(i))
            setF(8, SIZE - 8, true)                    // the always dark module
        }
        format(0)

        // the codewords, two columns at a time from the bottom right, zigzag, skipping the timing column and every function module
        var i = 0
        var right = SIZE - 1
        while (right >= 1) {
            if (right == 6) right = 5
            for (vert in 0 until SIZE) for (j in 0..1) {
                val x = right - j
                val upward = ((right + 1) and 2) == 0
                val y = if (upward) SIZE - 1 - vert else vert
                if (!func[y][x] && i < cw.size * 8) { modules[y][x] = ((cw[i shr 3] shr (7 - (i and 7))) and 1) != 0; i++ }
            }
            right -= 2
        }

        fun inverted(mask: Int, x: Int, y: Int) = when (mask) {
            0 -> (x + y) % 2 == 0
            1 -> y % 2 == 0
            2 -> x % 3 == 0
            3 -> (x + y) % 3 == 0
            4 -> (x / 3 + y / 2) % 2 == 0
            5 -> x * y % 2 + x * y % 3 == 0
            6 -> (x * y % 2 + x * y % 3) % 2 == 0
            else -> ((x + y) % 2 + x * y % 3) % 2 == 0
        }
        fun apply(mask: Int) { for (y in 0 until SIZE) for (x in 0 until SIZE) if (!func[y][x] && inverted(mask, x, y)) modules[y][x] = !modules[y][x] }
        fun penalty(): Int {
            var p = 0
            for (horiz in booleanArrayOf(true, false)) for (a in 0 until SIZE) {
                val line = BooleanArray(SIZE) { b -> if (horiz) modules[a][b] else modules[b][a] }
                var run = 1
                for (b in 1 until SIZE) {
                    if (line[b] == line[b - 1]) run++ else { if (run >= 5) p += 3 + run - 5; run = 1 }
                }
                if (run >= 5) p += 3 + run - 5
                val s = String(CharArray(SIZE) { if (line[it]) '1' else '0' })
                for (pat in arrayOf("10111010000", "00001011101")) {
                    var k = s.indexOf(pat)
                    while (k != -1) { p += 40; k = s.indexOf(pat, k + 1) }
                }
            }
            for (y in 0 until SIZE - 1) for (x in 0 until SIZE - 1) {
                val c = modules[y][x]
                if (c == modules[y][x + 1] && c == modules[y + 1][x] && c == modules[y + 1][x + 1]) p += 3
            }
            var dark = 0
            for (row in modules) for (v in row) if (v) dark++
            p += ((Math.abs(dark * 20 - SIZE * SIZE * 10) + SIZE * SIZE - 1) / (SIZE * SIZE) - 1) * 10
            return p
        }
        var best = 0
        var bestP = Int.MAX_VALUE
        for (m in 0..7) {
            apply(m); format(m)
            val pp = penalty()
            if (pp < bestP) { best = m; bestP = pp }
            apply(m)   // undo
        }
        apply(best); format(best)
        return modules
    }

    // arithmetic in GF(256) with the polynomial 0x11D, and the Reed-Solomon error correction codewords
    private fun mul(a: Int, b: Int): Int {
        var r = 0
        for (i in 7 downTo 0) { r = (r shl 1) xor ((r shr 7) * 0x11D); r = r xor (((b shr i) and 1) * a) }
        return r
    }

    private fun divisor(degree: Int): IntArray {
        val result = IntArray(degree); result[degree - 1] = 1
        var root = 1
        repeat(degree) {
            for (j in 0 until degree) {
                result[j] = mul(result[j], root)
                if (j + 1 < degree) result[j] = result[j] xor result[j + 1]
            }
            root = mul(root, 2)
        }
        return result
    }

    private fun remainder(data: List<Int>, div: IntArray): List<Int> {
        val result = IntArray(div.size)
        for (b in data) {
            val factor = b xor result[0]
            System.arraycopy(result, 1, result, 0, result.size - 1)
            result[result.size - 1] = 0
            for (i in div.indices) result[i] = result[i] xor mul(div[i], factor)
        }
        return result.toList()
    }
}
