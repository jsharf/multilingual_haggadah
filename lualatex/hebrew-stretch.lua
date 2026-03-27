-- hebrew-stretch.lua
-- Traditional Hebrew letter dilation (otiyot rechavot).
-- Scribes stretch specific letters to justify lines rather than
-- padding inter-word space. This hooks LuaTeX's line-breaking to
-- give those letters horizontal stretch.

-- The traditionally stretchable letters. Torah scribes mostly use
-- ה ד ל ר ת and the finals ם ך. Some traditions include א ב ח as well.
local stretchable = {
  [0x05D0] = true,  -- א alef (some traditions)
  [0x05D3] = true,  -- ד dalet
  [0x05D4] = true,  -- ה he
  [0x05DA] = true,  -- ך final kaf
  [0x05DC] = true,  -- ל lamed
  [0x05DD] = true,  -- ם final mem
  [0x05E8] = true,  -- ר resh
  [0x05EA] = true,  -- ת tav
}

local glyph_id = node.id("glyph")
local glue_id  = node.id("glue")

-- How much a stretchable letter can grow, as a fraction of its width.
-- Torah scrolls sometimes stretch a single ה to 10x its width; we're
-- more conservative for body text. Tune this.
local MAX_STRETCH = 1.5  -- up to 150% extra width

-- pre_linebreak_filter runs on each paragraph before TeX breaks it
-- into lines. We walk the node list, find stretchable Hebrew glyphs,
-- and insert zero-width stretchable glue right after each one. TeX's
-- justification then uses that glue instead of (or in addition to)
-- inter-word space.
--
-- This is the "glue after glyph" approach. It's simple and robust.
-- The visual effect: the letter appears to stretch because the
-- whitespace appears inside its trailing edge. For a more literal
-- glyph-scaling approach you'd use \pdfglyphtounicode + font
-- expansion, but that's engine-level fiddly.
local function add_stretch(head, groupcode)
  for n in node.traverse_id(glyph_id, head) do
    if stretchable[n.char] then
      local w = n.width
      local g = node.new(glue_id)
      g.width   = 0
      g.stretch = w * MAX_STRETCH
      g.stretch_order = 0  -- finite stretch, competes with word-space
      -- insert after the glyph
      head, g = node.insert_after(head, n, g)
    end
  end
  return head
end

luatexbase.add_to_callback(
  "pre_linebreak_filter",
  add_stretch,
  "hebrew_stretch.otiyot_rechavot"
)

-- Log on load so you know it's active.
texio.write_nl("hebrew-stretch.lua: otiyot rechavot enabled "
  .. "(MAX_STRETCH=" .. MAX_STRETCH .. ")")
