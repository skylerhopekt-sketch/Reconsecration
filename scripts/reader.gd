extends RefCounted
## Two independent cursors keep the index and the folded page in place.
## The archive owns discovery and read status. This class only lays out text.

const SHEET := "res://assets/folio_document.svg"
const FLYER := "res://assets/folio_flyer.svg"
const FILE_ICONS := {"letter":"DeskPapers","report":"LedgerBook","flyer":"Newspaper","document":"clue"}
const ROWS := 6
const FONT_SIZE := 18
const TEXT := Color("302417")
const SEPIA := Color("664323")
const EDGE := Color("62482988")
const PAGE_SIZE := Vector2(583,742)
const PANEL_SIZE := Vector2(1220,782)

var records: Array[Dictionary] = []
var record_id := ""
var index_page := 0
var paper_page := 0
var requested_page := -1
var section_pages: Array[Dictionary] = []
const VERSE_HEIGHT := 465.
var paper_rect := Rect2()
var lines := PackedStringArray()
var _body := ""
var _leading := 25
var _per_page := 18
var _spacing := 25
var _compact := false


func index_pages() -> int:
	return maxi(1,ceili(float(records.size())/ROWS))


func paper_pages() -> int:
	if not section_pages.is_empty():
		return section_pages.size()
	return maxi(1,ceili(float(lines.size())/_per_page))


func turn_index(delta: int) -> void:
	index_page = clampi(index_page+delta,0,index_pages()-1)


func turn_paper(delta: int) -> void:
	paper_page = clampi(paper_page+delta,0,paper_pages()-1)


# Keep numbered prayers intact. Shape their verses once and retain each
# subheading's place in the text instead of treating it as a new prayer.
func _verses(verses: PackedStringArray, face: Font, subheads: Array) -> Dictionary:
	var page := {"heading":verses[0], "rows":[], "gap":0., "height":0.}
	var gaps := maxi(0,verses.size()-2)
	for px in range(19,12,-1):
		page.rows.clear()
		var height := 0.
		for i in range(1,verses.size()):
			var heading := subheads.has(verses[i])
			var row := TextParagraph.new()
			row.width = floorf(PAGE_SIZE.x*540./660.)
			row.alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.break_flags = TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			row.add_string(verses[i],face,px+2 if heading else px)
			height += row.get_size().y
			page.rows.append({"text":row,"heading":heading})
		page.gap = clampf(floorf((VERSE_HEIGHT-height)/maxi(1,gaps)),0.,16.)
		page.height = height+gaps*page.gap
		if height+gaps*4. <= VERSE_HEIGHT:
			break
	return page


func _layout(id: String, body: String, face: Font, credited := false, sections: Array = [], subheads: Array = []) -> void:
	if id == record_id and body == _body:
		return
	record_id = id
	_body = body
	paper_page = 0
	lines.clear()
	section_pages.clear()
	if id.is_empty():
		return
	if not sections.is_empty():
		lines = body.split("\n\n",false)
		var verses := PackedStringArray()
		for paragraph in lines:
			if sections.has(paragraph) and not verses.is_empty():
				section_pages.append(_verses(verses,face,subheads))
				verses.clear()
			verses.append(paragraph)
		if not verses.is_empty():
			section_pages.append(_verses(verses,face,subheads))
		return
	# Shape once per selected document. Preserve paragraph breaks, including
	# blank lines, and allow a single unbroken word to wrap at the paper edge.
	var scale := PAGE_SIZE.x/660.0
	_leading = maxi(25,ceili(face.get_height(FONT_SIZE))+3)
	_per_page = maxi(1,floori((673*scale-121)/_leading))
	_compact = false
	_spacing = _leading
	for line in body.replace("\r\n","\n").replace("\r","\n").replace("\t","    ").split("\n",true):
		if line.is_empty():
			lines.append("")
			continue
		var paragraph := TextParagraph.new()
		paragraph.width = floorf(540*scale)
		paragraph.break_flags = TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		paragraph.add_string(line,face,FONT_SIZE)
		for i in paragraph.get_line_count():
			var span := paragraph.get_line_range(i)
			lines.append(line.substr(span.x,span.y-span.x))
	# Let short reports fit on one sheet, keeping a visible paragraph gap
	# and the same type size. Longer manuscripts keep their full leading.
	if lines.size() > _per_page:
		var blanks := lines.count("")
		var rows := lines.size()-blanks
		var leading := maxi(21,ceili(face.get_ascent(FONT_SIZE)+face.get_descent(FONT_SIZE)))
		var space := floori((673*scale-(122 if credited else 94)-rows*leading)/maxi(1,blanks))
		if space >= 6:
			_compact = true
			_spacing = mini(space,13)
			_leading = leading
			_per_page = lines.size()


func _index(hud, p: Vector2) -> void:
	var unread: int = hud.book.archive.unread_count()
	hud._label("Collected papers",p.x+44,p.y+136,332,26,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("%d unread" % unread if unread else "%d collected" % records.size(),p.x+362,p.y+133,145,15,hud.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(p.x+44,p.y+154,464)
	if records.is_empty():
		hud._badge("journal",p+Vector2(276,332),50,hud.MUTED)
		hud._center("No papers collected",p.x+276,p.y+430,436,24,hud.IVORY,hud.serif)
		hud._center("Recovered documents will appear here.",p.x+276,p.y+464,431,16,hud.PAPER)
	for row in ROWS:
		var i := index_page*ROWS+row
		if i >= records.size():
			break
		var entry: Dictionary = records[i]
		var box := Rect2(p.x+44,p.y+165+row*69,464,65)
		var hover: bool = hud._hit(box,"document",i)
		var current: bool = entry.id == record_id
		var ink: Color = hud.BRIGHT if hover or current else hud.IVORY
		var pos := box.position
		if hover or current:
			hud.draw_rect(box,Color("352d22") if current else Color("252520"))
		if current:
			hud.draw_rect(Rect2(pos,Vector2(2,box.size.y)),hud.GOLD)
		hud._icon(FILE_ICONS[entry.kind],pos+Vector2(29,33),30,hud.GOLD)
		hud._label(entry.get("short_title",entry.title),pos.x+58,pos.y+27,360,19,ink,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		var caption: String = entry.kind.capitalize()
		if entry.date:
			caption += "   ·   " + entry.date
		hud._label(caption,pos.x+58,pos.y+50,358,14,hud.PAPER)
		if hud.book.archive.unread(entry.id):
			hud.draw_circle(pos+Vector2(442,32),4.5,hud.BRIGHT)
		hud._rule(pos.x+58,pos.y+66,406)
	if index_pages() > 1:
		hud._button(Rect2(p.x+44,p.y+593,102,34),"Earlier","index_page",-1,index_page>0)
		hud._center("Index   %d / %d" % [index_page+1,index_pages()],p.x+276,p.y+616,210,15,hud.PAPER)
		hud._button(Rect2(p.x+406,p.y+593,102,34),"Later","index_page",1,index_page+1<index_pages())
	hud._rule(p.x+44,p.y+649,464)
	if record_id.is_empty():
		hud._button(Rect2(p.x+155,p.y+684,242,47),"Return to Finds","finds")
		return
	hud._button(Rect2(p.x+44,p.y+683,141,47),"Previous","paper_page",-1,paper_page>0)
	hud._center("Page %d / %d" % [paper_page+1,paper_pages()],p.x+276,p.y+712,158,16,hud.GOLD)
	hud._button(Rect2(p.x+367,p.y+683,141,47),"Next","paper_page",1,paper_page+1<paper_pages())


func _sheet(hud, record: Dictionary) -> void:
	var flyer: bool = record.get("kind","") == "flyer"
	hud.draw_rect(Rect2(paper_rect.position+Vector2(5,7),paper_rect.size),Color("04050880"))
	hud._image(FLYER if flyer else SHEET,paper_rect)
	var scale := paper_rect.size.x/660.0
	var pos := paper_rect.position+Vector2(60,91)*scale
	var w := 540*scale
	var mid := pos.x+w*.5
	if record.is_empty():
		var title := "Journal" if records.is_empty() else "Select a document"
		hud._icon("clue",Vector2(mid,pos.y+213),87,SEPIA)
		hud._center(title,mid,pos.y+299,w,31,TEXT,hud.serif)
		hud._rule(mid-105,pos.y+332,210,EDGE)
		hud._diamond(Vector2(mid,pos.y+332),4,SEPIA)
		hud._center("Flyers   ·   Letters   ·   Reports",mid,pos.y+382,w,18,SEPIA,hud.serif)
		return
	hud._label(record.kind.to_upper(),pos.x,pos.y+15,w*.45,14,SEPIA)
	hud._label("%d   /   %d" % [paper_page+1,paper_pages()],mid,pos.y+15,w*.5,14,SEPIA,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._center(record.title,mid,pos.y+54,w,28,TEXT,hud.serif)
	if not section_pages.is_empty():
		hud._rule(pos.x,pos.y+70,w,EDGE)
		hud._diamond(Vector2(mid,pos.y+70),4,SEPIA)
		var section: Dictionary = section_pages[paper_page]
		hud._center(section.heading,mid,pos.y+103,w,23,SEPIA,hud.serif)
		var top := pos.y+123.
		for verse: Dictionary in section.rows:
			verse.text.draw(hud.get_canvas_item(),Vector2(pos.x,top),SEPIA if verse.heading else TEXT)
			top += verse.text.get_size().y+section.gap
		return
	var source: String = record.byline
	if record.date:
		source += ("   ·   " if source else "") + record.date
	var rule := 99.
	if _compact and source.is_empty():
		rule = 71.
	else:
		hud._center(source,mid,pos.y+82,w,15,SEPIA)
	hud._rule(pos.x,pos.y+rule,w,EDGE)
	var first := paper_page*_per_page
	var y: float = pos.y+rule+10+hud.serif.get_ascent(FONT_SIZE)
	for i in mini(_per_page,lines.size()-first):
		var line := lines[first+i]
		hud.draw_string(hud.serif,Vector2(pos.x,y),line,HORIZONTAL_ALIGNMENT_LEFT,w,FONT_SIZE,TEXT)
		y += _spacing if line.is_empty() else _leading
	var objective: String = record.get("objective","")
	if objective and objective != record.body and paper_page == paper_pages()-1:
		hud._rule(pos.x,y+4,w,EDGE)
		hud._diamond(Vector2(mid,y+4),4,SEPIA)
		hud._center("Preparation",mid,y+35,w,21,SEPIA,hud.serif)
		hud._copy(objective,pos.x,y+63,w,16,false,TEXT)


# The first reading leaves the room visible. Returning through the journal
# uses the bound index, with the very same layout and page controls.
func _discovery(hud, selected: Dictionary) -> void:
	var size: Vector2 = hud.size
	paper_rect = Rect2(((size-PAGE_SIZE)*.5).round(),PAGE_SIZE)
	var left := 51.
	var width := minf(380.,paper_rect.position.x-left-44.)
	var right := size.x-left
	var top := paper_rect.position.y
	hud.draw_rect(Rect2(Vector2.ZERO,size),Color("09101794"))
	for depth in [23.,15.,9.,4.]:
		hud.draw_rect(paper_rect.grow(depth),Color("07070616"))
	_sheet(hud,selected)
	var header := Vector2(left,top+37)
	hud._icon("journal",header+Vector2(12,-6),27,hud.IVORY)
	hud._label("Journal    /    Documents",left+38,header.y,width-39,18,hud.IVORY)
	hud._button(Rect2(right-175,top+7,175,47),"Close    Esc","back")
	var y := top+116
	hud._label("COLLECTED  PAPERS",left,y-19,width-72,14,hud.BRIGHT)
	hud._label("%02d" % records.size(),left+width-70,y-19,70,15,hud.IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
	hud._rule(left,y-6,width,hud.GOLD)
	for row in ROWS:
		var i := index_page*ROWS+row
		if i >= records.size():
			break
		var entry: Dictionary = records[i]
		var rect := Rect2(left,y+row*62,width,60)
		var hover: bool = hud._hit(rect,"document",i)
		var current: bool = entry.id == record_id
		var ink: Color = TEXT if current else hud.BRIGHT if hover else hud.IVORY
		var tint: Color = SEPIA if current else hud.GOLD
		hud.draw_rect(rect,hud.IVORY if current else Color("32332cf0") if hover else Color("080d11d9"))
		if entry.id == hud.game.discovery_id:
			hud._diamond(rect.position+Vector2(17,30),5,tint)
		var pos := rect.position+Vector2(34,0)
		hud._label(entry.get("short_title",entry.title),pos.x,pos.y+26,width-48,20,ink,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		var caption: String = entry.kind.capitalize()
		if entry.id == hud.game.discovery_id:
			caption += "   ·   Just found"
		hud._label(caption,pos.x,pos.y+47,width-48,14,tint)
	if index_pages() > 1:
		var nav := y+ROWS*62+12
		hud._button(Rect2(left,nav,95,36),"Earlier","index_page",-1,index_page>0)
		hud._center("%d / %d" % [index_page+1,index_pages()],left+width*.5,nav+24,width-193,15,hud.IVORY)
		hud._button(Rect2(left+width-95,nav,95,36),"Later","index_page",1,index_page+1<index_pages())
	if paper_pages() > 1:
		var x := paper_rect.end.x+42
		var nav := paper_rect.end.y-51
		hud._button(Rect2(x,nav,122,42),"Previous","paper_page",-1,paper_page>0)
		hud._button(Rect2(x+132,nav,122,42),"Next","paper_page",1,paper_page+1<paper_pages())
	var foot := paper_rect.end.y-46
	hud._icon("check",Vector2(left+13,foot-6),25,hud.VERDIGRIS)
	hud._label("Filed in your journal",left+37,foot,width-40,19,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	hud._label("J    ·    Read again",left+37,foot+27,width-40,15,hud.BRIGHT)


func draw(hud, entering: bool, discovery := false) -> void:
	records = hud.book.archive.collected()
	var active: String = hud.game.document_id
	var selected: Dictionary = {}
	if entering:
		index_page = 0
	for i in records.size():
		if records[i].id == active:
			selected = records[i]
			if entering:
				index_page = floori(float(i)/ROWS)
			break
	_layout(selected.get("id",""),selected.get("body",""),hud.serif,selected.get("byline","") != "" or selected.get("date","") != "",
			selected.get("sections",[]),selected.get("subheads",[]))
	if requested_page >= 0:
		paper_page = clampi(requested_page,0,paper_pages()-1)
		requested_page = -1
	turn_index(0)
	if discovery:
		_discovery(hud,selected)
		return
	var panel := Rect2((hud.size-PANEL_SIZE)*.5,PANEL_SIZE)
	var p := panel.position
	paper_rect = Rect2(p+Vector2(549,20),PAGE_SIZE)
	hud.draw_rect(panel.grow(7),Color("04070a88"))
	hud.draw_rect(panel,Color("101518fa"))
	hud.draw_rect(panel,hud.RULE,false)
	hud.draw_rect(panel.grow(-7),hud.RULE,false)
	hud._corners(panel,hud.GOLD)
	hud._journal_tabs(p)
	var close := Rect2(p.x+1150,p.y+32,43,43)
	var hover: bool = hud._hit(close,"back")
	hud._icon("close",close.get_center(),27,hud.BRIGHT if hover else hud.PAPER)
	_index(hud,p)
	_sheet(hud,selected)
