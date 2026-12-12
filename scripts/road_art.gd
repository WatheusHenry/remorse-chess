class_name RoadArt
extends RefCounted
## Matrizes de pixel art das paradas e relíquias. Contorno de um pixel na resolução da peça.
const PALETTE := {
	"x": "#20111d", "w": "#fff1cf", "c": "#e4ba83", "o": "#de843f", "r": "#d7454c",
	"R": "#86283e", "b": "#9b5739", "B": "#623344", "g": "#ffce52", "y": "#fff67e",
	"s": "#827487", "S": "#574760", "l": "#c6b6bc", "a": "#60c1bc", "A": "#306375",
	"p": "#ad77d3", "P": "#674686", "u": "#93da8b", "U": "#408377",
}
const PATTERNS := {
	"forge": [
		"...........sll..",
		"...........sls..",
		".....ro....sls..",
		"....rorrr..sls..",
		"...rorrrrrRsls..",
		"..rorrrrrrrRRR..",
		".rrrrrrrrrrrRRR.",
		"..cbbbbbbbbbbB..",
		"..bcBccBssssbB..",
		"..bcBbbSsxxssB..",
		"..bbbbbsxrxxsB..",
		"lllllllsxogrsB..",
		".sslsS.sgyogsB..",
		"..SlS..sssssss..",
		".sssssSSSSSSSSS."],
	"camp": [
		".......gggg.....",
		".......booo.....",
		".......b........",
		"......wcc.......",
		".....wwccc......",
		".....wccoco.....",
		"....wwccooco....",
		"...wwccboocoo...",
		"...wwcxbbooco...",
		"..wwcxxbboocco..",
		"..wwcxxBboocco..",
		".wwcxxxBboocooo.",
		".wcxxxxBboooooo.",
		"bbbBBBBBbbbbbbb.",
		"...........ryr..",
		"..........bogob."],
	"oracle": [
		".......g........",
		"......ggg.......",
		".......g........",
		".....ppppp......",
		"....ppppppP.....",
		"...ppppppPPP....",
		"..ppppppPPPPP...",
		".PPPPPPPPPPPPP..",
		"...lcgggggcs....",
		"...lcBaaaBcs....",
		"...lcawwwacs....",
		"...lcBaAaBcs....",
		"...lcBBgBBcs....",
		"..llsssssllss...",
		".sssssssssssss.."],
	"dice": [
		".....ggggg......",
		"....goooogg.....",
		"....goggoog.....",
		"....gggoog......",
		"...RRgggggRR....",
		"..rorrorrorrR...",
		".rorrorrorrorr..",
		"..boccccccccB...",
		"..bcBbbbbbbbB...",
		"..bcBxxBgggbB...",
		"..bcBxxBgogbB...",
		"..bcBxxBgggbB...",
		"..bcBxxBbbwwwww.",
		".bbbBxxBbbwxwww.",
		"..........wwxww.",
		"..........wwwxw."],
	"altar": [
		".......r........",
		"......ror.......",
		"..s...ryr....s..",
		"..ls...r....ls..",
		"..ls........ls..",
		"...ls..rr..ls...",
		"...SlrrrrrrsS...",
		"....SrrwwrrS....",
		".....SrrrrS.....",
		"...llssrrssll...",
		"...sSSSrrSSSs...",
		"....sSSrrSSs....",
		"...lsSSrrSSsl...",
		"..sssSSrrSSsss..",
		".sSSSSSrrSSSSSs."],
	"library": [
		".......g........",
		"......aaa.......",
		".....aaaaA......",
		"....aaaaAAA.....",
		"...aaaaAAAAA....",
		"..aaAAgggAAAA...",
		".AAAAAAAAAAAAA..",
		"..cbbbbbbbbbB...",
		"..cbwwbxwwwbB...",
		"..cbwcwwccwbB...",
		"..cboowwcoobB...",
		"..cbbbbbbbbbB...",
		"..cbrguBprgbB...",
		"..cbRgUBPRgbB...",
		".bbbbbbbbbbbbB.."],
	"event": [
		"......gggg......",
		".....gwgggg.....",
		".....gg..gg.....",
		".........gg.....",
		"........gg......",
		".......gg.......",
		"................",
		".......gg.......",
		".......bb.......",
		"...cccccccccc...",
		"...bbbbbbbbbbb..",
		"..bbbbbbbbbbb...",
		".......bb.......",
		".......bb.......",
		"...u...bb..uu...",
		"..UUUbbbbbUUUU.."],
	"arena": [
		"..brrr....brrr..",
		"..brR.....brR...",
		"..b.......b.....",
		".lls.lls.lls.lls",
		".lss.lss.lss.lss",
		".sllllllllllllls",
		".sssxsssxsssxsss",
		".sssxsssxsssxsss",
		".sSSSSSSSSSSSSSs",
		"..cllgggggglllc.",
		"..clsSSxxSSsssc.",
		"..clSxxxxxxSssc.",
		"..clSxxxxxxSssc.",
		"..sssxxxxxxssss.",
		".SSSSSSSSSSSSSSS"],
	"coroa": ["....g....","g..ggg..g","ggggggggg",".ggrrrgg.",".oogrgoo.",".ggggggg."],
	"livro": ["..wwwwww.",".pPPPPPP.",".pPwwwwP.",".pPwxxwP.",".pPPwwPP.",".pPPPPPP.",".Pcccccc."],
	"sino": ["....o....","...ggg...","..gyggo..","..gyggo..","..ggggo..",".ggggggo.","....o...."],
	"bandeira": ["..g......","..baaaaa.","..bawwA..","..baawaa.","..bAAAAA.","..b......","..b......"],
	"esperanca": ["....a....","...awa...","..awwwa..",".awwywwa.","..awwwa..","...awa...","....a...."],
	"contrato": [".cccccc..","..wwwww..","..wBBww..","..wwwrrr.","..wBwrgr.","..wwwrrr.",".ccccc..."],
}
static var _textures := {}


static func texture(key: String) -> ImageTexture:
	if _textures.has(key):
		return _textures[key]
	var rows: Array = PATTERNS[key]
	var side := 18 if key in Roadside.NAMES else 11
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	for outline in [true, false]:
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == ".":
					continue
				var pos := Vector2i(x + 1, y + (side - rows.size()) / 2)
				if outline:
					for dir in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
						img.set_pixelv(pos + dir, Color(PALETTE.x))
				else:
					img.set_pixelv(pos, Color(PALETTE[row[x]]))
	img.resize(52 if side == 18 else 20, 52 if side == 18 else 20, Image.INTERPOLATE_NEAREST)
	_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]
