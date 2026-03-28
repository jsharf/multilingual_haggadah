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

-- Unicode → .wide glyph name + aesthetic priority.
-- Higher priority = preferred for stretching. Scribal tradition
-- favors letters with clean horizontal strokes that stay legible
-- when wide. ה ת ד ר are the classics; א כ less so.
local wide_names = {
  [0x05D4] = {name="uni05D4.wide", pri=5},  -- ה he     (best)
  [0x05EA] = {name="uni05EA.wide", pri=5},  -- ת tav
  [0x05D3] = {name="uni05D3.wide", pri=4},  -- ד dalet
  [0x05E8] = {name="uni05E8.wide", pri=4},  -- ר resh
  [0x05DC] = {name="uni05DC.wide", pri=3},  -- ל lamed
  [0x05DD] = {name="uni05DD.wide", pri=3},  -- ם final mem
  [0x05DB] = {name="uni05DB.wide", pri=2},  -- כ kaf
  [0x05D0] = {name="uni05D0.wide", pri=1},  -- א alef   (last resort)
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
  for ucode, spec in pairs(wide_names) do
    local base = fdata.characters[ucode]
    if base then
      local wide_slot = slot_of_name and slot_of_name(fid, spec.name)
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
          pri = spec.pri,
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

-- Calculate slack in a line (sp). Handles two cases:
--   1. Finite-stretch lines (normal justification): slack is
--      glue_set × total finite stretch.
--   2. Fil-padded lines (\\-broken song verses): slack is
--      target width − natural width. We also kill the fil glue
--      so the stretched letters actually fill the line.
local function line_slack(line)
  if line.glue_sign ~= 1 then return 0, false end
  if line.glue_order == 0 then
    -- Finite stretch: sum it up.
    local total = 0
    for g in node.traverse_id(glue_id, line.head) do
      if g.stretch_order == 0 then
        total = total + g.stretch
      end
    end
    return total * line.glue_set, false
  else
    -- Fil-padded: natural width vs target.
    local natural = node.dimensions(line.head)
    local slack = line.width - natural
    return slack, true  -- true = needs fil glue zeroed
  end
end

local function kill_fil(line)
  for g in node.traverse_id(glue_id, line.head) do
    if g.stretch_order > 0 then
      g.stretch = 0
      g.stretch_order = 0
    end
  end
end

-- Minimum slack before we bother.
local MIN_SLACK = 0.5 * 65536
-- Per-letter expansion cap (thousandths). 30% max distortion.
local MAX_EXPANSION = 300
-- How much slack one wide-letter swap comfortably handles (sp).
-- Used to decide how many letters to stretch. ~4pt.
local SLACK_PER_LETTER = 4 * 65536

local function widen_lines(head, groupcode)
  -- Count lines in this paragraph. Single-line paragraphs
  -- (titles, inline Hebrew) shouldn't get fil-stretching.
  local line_count = 0
  local last_line = nil
  for line in node.traverse_id(hlist_id, head) do
    line_count = line_count + 1
    last_line = line
  end
  for line in node.traverse_id(hlist_id, head) do
    stats.lines_seen = stats.lines_seen + 1
    local slack, is_fil = line_slack(line)
    -- Skip fil-stretching for: single-line paragraphs (titles),
    -- the last line of any paragraph (\parfillskip), and lines
    -- where slack is a large fraction of width (short song verses
    -- — forcing these to justify looks bad no matter what absorbs
    -- the slack).
    if is_fil and (line_count == 1 or line == last_line) then
      slack = 0
    end
    -- Don't attempt to justify if slack > 20% of line width.
    -- Short verses stay ragged; nearly-full lines get stretched.
    if slack > line.width * 0.20 then
      slack = 0
    end
    if slack > MIN_SLACK then
      -- Collect all stretchable candidates in the line.
      local candidates = {}
      for g in node.traverse_id(glyph_id, line.head) do
        local w = get_wide_map(g.font)[g.char]
        if w and w.gain > 0 then
          candidates[#candidates+1] = {node=g, w=w}
        end
      end
      if #candidates > 0 then
        stats.lines_stretched = stats.lines_stretched + 1
        -- How many letters to stretch: scale with slack, cap at
        -- what's available. Spread evenly, prefer the latter ones
        -- (end-of-line visually in RTL).
        local n = math.min(
          #candidates,
          math.max(1, math.ceil(slack / SLACK_PER_LETTER))
        )
        local per = slack / n
        -- Sort by priority (high first), then by position (spread
        -- across line). Take top n.
        table.sort(candidates, function(a,b)
          if a.w.pri ~= b.w.pri then return a.w.pri > b.w.pri end
          return false  -- stable: keep line order within same pri
        end)
        for i = 1, n do
          local c = candidates[i]
          c.node.char = c.w.slot
          -- Changing .char doesn't auto-update .width; set it so
          -- the repack measures correctly.
          c.node.width = c.w.wide_w
          stats.swaps = stats.swaps + 1
          local remaining = per - c.w.gain
          if remaining ~= 0 and c.w.wide_w > 0 then
            local ef = math.floor(1000 * remaining / c.w.wide_w)
            if ef > MAX_EXPANSION then ef = MAX_EXPANSION end
            if ef < -MAX_EXPANSION then ef = -MAX_EXPANSION end
            c.node.expansion_factor = ef
            -- Width with expansion applied, for accurate repack.
            c.node.width = math.floor(c.w.wide_w * (1000 + ef) / 1000)
          end
        end
        if is_fil then kill_fil(line) end
        -- Repack so glue recalculates.
        local repacked = node.hpack(line.head, line.width, "exactly")
        line.glue_set   = repacked.glue_set
        line.glue_sign  = repacked.glue_sign
        line.glue_order = repacked.glue_order
        repacked.head = nil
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
