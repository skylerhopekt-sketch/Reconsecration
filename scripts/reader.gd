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
var paper_rect := Rect2()
var lines := PackedStringArray()
var _body := ""
var _leading := 25
var _per_page := 18


func index_pages() -> int:
	return maxi(1,ceili(float(records.size())/ROWS))


func paper_pages() -> int:
	return maxi(1,ceili(float(lines.size())/_per_page))


func turn_index(delta: int) -> void:
	index_page = clampi(index_page+delta,0,index_pages()-1)


func turn_paper(delta: int) -> void:
	paper_page = clampi(paper_page+delta,0,paper_pages()-1)


func _layout(id: String, body: String, face: Font) -> void:
	if id == record_id and body == _body:
		return
	record_id = id
	_body = body
	paper_page = 0
	lines.clear()
	if id.is_empty():
		return
	# Shape once per selected document. Preserve paragraph breaks, including
	# blank lines, and allow a single unbroken word to wrap at the paper edge.
	var scale := PAGE_SIZE.x/660.0
	_leading = maxi(25,ceili(face.get_height(FONT_SIZE))+3)
	_per_page = maxi(1,floori((673*scale-121)/_leading))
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
		hud._label(entry.title,pos.x+58,pos.y+27,360,19,ink,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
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
	var source: String = record.byline
	if record.date:
		source += ("   ·   " if source else "") + record.date
	hud._center(source,mid,pos.y+82,w,15,SEPIA)
	hud._rule(pos.x,pos.y+99,w,EDGE)
	var first := paper_page*_per_page
	for i in mini(_per_page,lines.size()-first):
		hud.draw_string(hud.serif,Vector2(pos.x,pos.y+109+hud.serif.get_ascent(FONT_SIZE)+i*_leading),lines[first+i],HORIZONTAL_ALIGNMENT_LEFT,w,FONT_SIZE,TEXT)


func draw(hud, entering: bool) -> void:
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
	_layout(selected.get("id",""),selected.get("body",""),hud.serif)
	turn_index(0)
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
