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

-- Kinsoku (禁則) — punctuation that must not start a line.
-- Break BEFORE these would orphan them.
local no_break_before = {
  [0x3002] = true,  -- 。
  [0x3001] = true,  -- 、
  [0xFF0C] = true,  -- ，
  [0xFF1A] = true,  -- ：
  [0xFF1B] = true,  -- ；
  [0xFF1F] = true,  -- ？
  [0xFF01] = true,  -- ！
  [0x300D] = true,  -- 」
  [0x300F] = true,  -- 』
  [0xFF09] = true,  -- ）
  [0x3011] = true,  -- 】
  [0x300B] = true,  -- 》
  [0x3009] = true,  -- 〉
  [0x2014] = true,  -- — (em dash, part of ——)
  [0x2026] = true,  -- …
}
-- Punctuation that must not end a line — break AFTER these
-- would leave them dangling.
local no_break_after = {
  [0x300C] = true,  -- 「
  [0x300E] = true,  -- 『
  [0xFF08] = true,  -- （
  [0x3010] = true,  -- 【
  [0x300A] = true,  -- 《
  [0x3008] = true,  -- 〈
}

local function cjk_break(head, groupcode)
  local prev = nil
  for n in node.traverse_id(glyph_id, head) do
    if prev and is_cjk(prev.char) and is_cjk(n.char)
       and not no_break_before[n.char]
       and not no_break_after[prev.char] then
      local p = node.new(penalty_id)
      p.penalty = 0
      local g = node.new(glue_id)
      g.width = 0
      g.stretch = 65536  -- 1pt
      g.shrink = 0
      head = node.insert_before(head, n, p)
      head = node.insert_before(head, n, g)
    end
    prev = n
  end
  return head
end

luatexbase.add_to_callback(
  "pre_linebreak_filter",
  cjk_break,
  "cjk_break.allow_breaks"
)

texio.write_nl("cjk-break.lua: CJK line breaking enabled")
