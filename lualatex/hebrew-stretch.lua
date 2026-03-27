-- hebrew-stretch.lua
-- Otiyot rechavot (wide-letter justification) for LuaTeX.
--
-- SBL Hebrew ships hand-drawn .wide variants for the traditional
-- stretchable letters. This hooks post_linebreak_filter: for each
-- line that used stretch, swap one stretchable glyph for its .wide
-- variant, then fine-tune with expansion_factor to absorb the
-- exact remaining slack. Result: justified Hebrew with scribal
-- wide letters instead of padded word-space.
--
-- The wide variants have correct proportions (extended horizontal
-- strokes, unchanged verticals — the way a sofer draws them).
-- Expansion on top is small and applied to an already-correct
-- shape, so distortion is minimal.

local glyph_id = node.id("glyph")
local hlist_id = node.id("hlist")
local glue_id  = node.id("glue")

-- Debug counters (declared early so closures capture them).
local stats = {lines_seen=0, lines_stretched=0, swaps=0, fonts_mapped=0}

-- Unicode → .wide glyph name (SBL Hebrew's naming scheme).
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

-- Per-font cache: for each font id, map base char → {wide_slot, gain}.
local font_cache = {}

-- luaotfload's API for glyph-name → slot. Works in both node and
-- harf mode (the .characters table doesn't expose names in harf).
local slot_of_name = luaotfload and luaotfload.aux
                     and luaotfload.aux.slot_of_name

local function get_wide_map(fid)
  local m = font_cache[fid]
  if m then return m end
  m = {}
  font_cache[fid] = m
  stats.fonts_mapped = stats.fonts_mapped + 1
  local fdata = font.getfont(fid)
  if not (fdata and fdata.characters) then return m end
  -- Only bother if this font has Hebrew letters at all.
  if not fdata.characters[0x05D0] then return m end

  local mapped = 0
  for ucode, widename in pairs(wide_names) do
    local base = fdata.characters[ucode]
    if base then
      local wide_slot = slot_of_name and slot_of_name(fid, widename)
      if wide_slot then
        -- For width, prefer the characters table; fall back to
        -- querying the font directly.
        local wide = fdata.characters[wide_slot]
        local wide_w = (wide and wide.width) or 0
        if wide_w == 0 then
          -- harf-mode fonts may not have all glyphs in .characters.
          -- Add the character so we can set .char to it later.
          font.addcharacters(fid, {characters={[wide_slot]={width=0}}})
          wide = font.getfont(fid).characters[wide_slot]
          wide_w = (wide and wide.width) or base.width * 1.5
        end
        m[ucode] = {
          slot = wide_slot,
          gain = wide_w - (base.width or 0),
          wide_w = wide_w,
        }
        mapped = mapped + 1
      end
    end
  end
  if mapped > 0 then
    texio.write_nl(string.format(
      "hebrew-stretch: font %d: %d wide variants mapped", fid, mapped))
  end
  return m
end

-- Sum finite stretch in a line (scaled points).
local function line_slack(line)
  if line.glue_sign ~= 1 or line.glue_order ~= 0 then
    return 0  -- not stretched, or infinite stretch (fil/fill)
  end
  local total_stretch = 0
  for g in node.traverse_id(glue_id, line.head) do
    if g.stretch_order == 0 then
      total_stretch = total_stretch + g.stretch
    end
  end
  return total_stretch * line.glue_set
end

-- Minimum slack (sp) before we bother stretching a letter.
-- Lowered for testing; raise if it over-stretches.
local MIN_SLACK = 0.5 * 65536

-- Cap expansion so we don't grotesquely distort. 30% max.
local MAX_EXPANSION = 300

local function widen_lines(head, groupcode)
  for line in node.traverse_id(hlist_id, head) do
    stats.lines_seen = stats.lines_seen + 1
    local slack = line_slack(line)
    if slack > MIN_SLACK then
      stats.lines_stretched = stats.lines_stretched + 1
      -- Find the last stretchable glyph in the line (RTL text:
      -- "last" in node order is visually leftmost, which reads as
      -- end-of-line — the traditional spot for a stretched letter).
      local target, target_w = nil, nil
      for g in node.traverse_id(glyph_id, line.head) do
        local wmap = get_wide_map(g.font)
        local w = wmap[g.char]
        if w and w.gain > 0 then
          target, target_w = g, w
        end
      end
      if target then
        stats.swaps = stats.swaps + 1
        -- Swap to wide variant.
        target.char = target_w.slot
        local remaining = slack - target_w.gain
        -- Fine-tune with expansion_factor (thousandths).
        -- rendered_w = wide_w * (1 + ef/1000), so
        -- ef = 1000 * remaining / wide_w
        if remaining ~= 0 and target_w.wide_w > 0 then
          local ef = math.floor(1000 * remaining / target_w.wide_w)
          -- Clamp. Negative ef shrinks (if wide overshot); cap
          -- positive so we don't distort past recognizability.
          if ef > MAX_EXPANSION then ef = MAX_EXPANSION end
          if ef < -MAX_EXPANSION then ef = -MAX_EXPANSION end
          target.expansion_factor = ef
        end
        -- Repack so glue_set recalculates with new content width.
        local repacked = node.hpack(line.head, line.width, "exactly")
        line.glue_set   = repacked.glue_set
        line.glue_sign  = repacked.glue_sign
        line.glue_order = repacked.glue_order
        repacked.head = nil  -- don't free our nodes
        node.free(repacked)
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

texio.write_nl("hebrew-stretch.lua LOADED: otiyot rechavot enabled "
  .. "(wide variant + expansion fine-tuning)")

luatexbase.add_to_callback("wrapup_run", function()
  texio.write_nl(string.format(
    "hebrew-stretch STATS: %d lines seen, %d stretched, %d swaps, %d fonts mapped",
    stats.lines_seen, stats.lines_stretched, stats.swaps, stats.fonts_mapped))
end, "hebrew_stretch.stats")
