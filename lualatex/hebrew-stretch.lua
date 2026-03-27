-- hebrew-stretch.lua
-- Otiyot rechavot (wide letters) for justification.
--
-- SBL Hebrew has hand-drawn .wide variants for the traditional
-- stretchable letters (א ד ה כ ל ם ר ת). This hooks
-- post_linebreak_filter: after TeX has broken paragraphs into
-- lines, for any line that used stretch (underfull), swap some
-- stretchable glyphs for their wide variants to absorb the slack.
--
-- This is the real thing — the wide glyphs are designed by the
-- font author with extended horizontal strokes and unchanged
-- verticals, the way a scribe would draw them.

local glyph_id = node.id("glyph")
local hlist_id = node.id("hlist")
local glue_id  = node.id("glue")

-- Unicode → wide-glyph-name mapping (SBL Hebrew's naming).
local wide_names = {
  [0x05D0] = "uni05D0.wide",  -- א alef
  [0x05D3] = "uni05D3.wide",  -- ד dalet
  [0x05D4] = "uni05D4.wide",  -- ה he
  [0x05DB] = "uni05DB.wide",  -- כ kaf
  [0x05DC] = "uni05DC.wide",  -- ל lamed
  [0x05DD] = "uni05DD.wide",  -- ם final mem
  [0x05E8] = "uni05E8.wide",  -- ר resh
  [0x05EA] = "uni05EA.wide",  -- ת tav
}

-- Per-font cache: base glyph id → wide glyph id.
-- Populated lazily the first time we see a font.
local font_cache = {}

local function get_wide_map(fid)
  if font_cache[fid] then return font_cache[fid] end
  local m = {}
  local fdata = font.getfont(fid)
  if not fdata or not fdata.characters then
    font_cache[fid] = m
    return m
  end
  -- Build name→slot index for this font.
  local name_to_slot = {}
  for slot, chardata in pairs(fdata.characters) do
    if chardata.name then name_to_slot[chardata.name] = slot end
  end
  -- Map each stretchable char's slot to its .wide slot.
  for ucode, widename in pairs(wide_names) do
    local base_slot = fdata.characters[ucode] and ucode
    local wide_slot = name_to_slot[widename]
    if base_slot and wide_slot then
      local base_w = fdata.characters[base_slot].width or 0
      local wide_w = fdata.characters[wide_slot].width or 0
      m[base_slot] = {slot = wide_slot, gain = wide_w - base_w}
    end
  end
  font_cache[fid] = m
  return m
end

-- After line breaking: for each line, if it's stretched, swap
-- stretchable glyphs for wide variants until the slack is gone
-- (or we run out of candidates).
local function widen_lines(head, groupcode)
  for line in node.traverse_id(hlist_id, head) do
    -- glue_set > 0 and glue_sign == 1 means the line is stretched.
    if line.glue_sign == 1 and line.glue_set > 0 then
      -- How much stretch did this line use? (in scaled points)
      -- glue_set is the ratio; we want the actual excess.
      -- Simplest heuristic: keep swapping until glue_set drops.
      -- We'll iterate glyphs, swap the first swappable one, and
      -- let repacking handle the rest. Do a bounded number of
      -- swaps per line so we don't over-widen.
      local swaps = 0
      for g in node.traverse_id(glyph_id, line.head) do
        local wmap = get_wide_map(g.font)
        local w = wmap[g.char]
        if w and w.gain > 0 then
          g.char = w.slot
          swaps = swaps + 1
          if swaps >= 2 then break end  -- at most 2 wide letters/line
        end
      end
      -- Repack the line so widths recalculate.
      if swaps > 0 then
        local new = node.hpack(line.head, line.width, "exactly")
        new.head = line.head  -- keep the list, just recompute
        line.glue_set  = new.glue_set
        line.glue_sign = new.glue_sign
        line.glue_order = new.glue_order
        node.free(new)
      end
    end
  end
  return head
end

luatexbase.add_to_callback(
  "post_linebreak_filter",
  widen_lines,
  "hebrew_stretch.otiyot_rechavot"
)

texio.write_nl("hebrew-stretch.lua: otiyot rechavot enabled "
  .. "(using .wide glyph variants)")
