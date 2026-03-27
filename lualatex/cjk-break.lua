-- cjk-break.lua
-- Allow line breaks between CJK characters under LuaTeX.
-- XeTeX has \XeTeXlinebreaklocale; LuaTeX doesn't, so we do it
-- at the node level: insert a penalty+glue pair after each CJK
-- glyph so TeX can break there.

local glyph_id   = node.id("glyph")
local glue_id    = node.id("glue")
local penalty_id = node.id("penalty")

-- CJK Unified Ideographs + common punctuation ranges.
local function is_cjk(c)
  return (c >= 0x4E00 and c <= 0x9FFF)   -- CJK Unified Ideographs
      or (c >= 0x3400 and c <= 0x4DBF)   -- CJK Ext A
      or (c >= 0x3000 and c <= 0x303F)   -- CJK punctuation
      or (c >= 0xFF00 and c <= 0xFFEF)   -- Fullwidth forms
end

local function cjk_break(head, groupcode)
  local prev_cjk = false
  for n in node.traverse_id(glyph_id, head) do
    local this_cjk = is_cjk(n.char)
    -- Insert break point BEFORE a CJK glyph if the previous glyph
    -- was also CJK (so we allow breaks between any two CJK chars).
    if this_cjk and prev_cjk then
      local p = node.new(penalty_id)
      p.penalty = 0  -- neutral: break allowed, not encouraged
      local g = node.new(glue_id)
      g.width = 0
      g.stretch = 65536  -- 1pt stretch (scaled points)
      g.shrink = 0
      head = node.insert_before(head, n, p)
      head = node.insert_before(head, n, g)
    end
    prev_cjk = this_cjk
  end
  return head
end

luatexbase.add_to_callback(
  "pre_linebreak_filter",
  cjk_break,
  "cjk_break.allow_breaks"
)

texio.write_nl("cjk-break.lua: CJK line breaking enabled")
