extends "res://tools/proof.gd"
## 두 판의 같은 화면에 뜬 글자를 모두 적는다: say:이름 → out/이름.txt
func perform(op):
	if not op.begins_with("say:"):
		await super.perform(op)
		return
	await frames(4)
	var lines=spoken(app)
	var art=load("res://ui/art.gd")
	if "census" in art:
		art.census=[]
		redraw(app)
		await frames(3)
		for row in art.census:
			if is_instance_valid(row[0]) and row[0].is_visible_in_tree() and row[0].get_viewport()==root and str(row[2]).strip_edges():lines.append("~"+str(row[2]))
		art.census=null
	DirAccess.make_dir_recursive_absolute(out)
	var f=FileAccess.open(out.path_join(op.substr(4)+".txt"),FileAccess.WRITE)
	f.store_string("\n".join(lines.map(func(v):return v.replace("\n"," / "))))
	f.close()

func redraw(node):
	for c in node.get_children():
		if c is Window:continue
		if c is CanvasItem and c.is_visible_in_tree():c.queue_redraw()
		redraw(c)
