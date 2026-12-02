extends Node
class_name QuestSystem

## P8: 任务系统 (支持任务ID、前置任务、条件校验、奖励发放)

var quests: Dictionary = {}
var completed: Dictionary = {}

func register_quest(q: Dictionary) -> void:
	quests[String(q.get("id", ""))] = q

func is_unlocked(qid: String) -> bool:
	if not quests.has(qid):
		return false
	var prereq := String(quests[qid].get("prereq", ""))
	return prereq == "" or completed.has(prereq)

func complete_quest(qid: String) -> Dictionary:
	if not is_unlocked(qid) or completed.has(qid):
		return {"ok": false}
	completed[qid] = true
	return {"ok": true, "reward": quests[qid].get("reward", {})}
