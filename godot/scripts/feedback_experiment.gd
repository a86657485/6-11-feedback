extends RefCounted

## 微波炉单轮教学模型。两个方案使用相同的期望值和起始食物温度。

const CASE_NAMES := ["低于期望", "等于期望", "高于期望"]
const CASE_OFFSETS := [-8, 0, 8]
const HEAT_GAIN := 4


static func sample_temperature(target: int, sample: int) -> int:
	return target + int(CASE_OFFSETS[sample])


static func run_trial(target: int, sample: int, plan: Dictionary) -> Dictionary:
	var temperature := sample_temperature(target, sample)
	var trial := {
		"case": sample,
		"target": target,
		"temperature": temperature,
		"timerNext": temperature + HEAT_GAIN,
		"detected": null,
		"nextDetection": null,
		"comparison": "未能比较",
		"command": "未发出加热指令",
		"valid": false,
	}
	if plan["detect"]:
		trial["detected"] = temperature
	if plan["compute"] == "time_only":
		trial["comparison"] = "只读时间，未比较温度"
		trial["command"] = "继续加热" if plan["output"] == "heat_or_not" else "只发提示音"
		return trial
	if not plan["detect"]:
		trial["comparison"] = "缺少检测，计算端收不到读数"
		return trial
	if not plan["edgeBack"]:
		trial["comparison"] = "已有读数，回边未送到计算端"
		return trial
	if plan["input"] != "setpoint_temp" or plan["replacedSetpoint"]:
		trial["comparison"] = "计算端缺少温度期望值"
		return trial
	if plan["compute"] != "compare_then_command":
		trial["comparison"] = "还未设置温度比较规则"
		return trial
	trial["comparison"] = "%d ℃ %s %d ℃" % [temperature, ["＜", "＝", "＞"][sample], target]
	if plan["output"] != "heat_or_not":
		trial["command"] = "只发提示音，无法控制加热"
		return trial
	var should_heat := temperature < target
	trial["command"] = "继续加热" if should_heat else "停止加热"
	trial["nextDetection"] = temperature + (HEAT_GAIN if should_heat else 0)
	trial["valid"] = true
	return trial
