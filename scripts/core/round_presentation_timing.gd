extends Resource
## 客户端与专服共用的开场、停盘和结算时序。

const DEFAULT_TURN_INTRO_SECONDS := 1.0
const INITIAL_CAMERA_RETURN_SECONDS := 0.35
const RESULT_CAMERA_LIFT_SECONDS := 0.27
const RESULT_REVEAL_SECONDS := 0.32
const RESULT_CARD_MOVE_SECONDS := 0.26
const RESULT_CARD_HOLD_SECONDS := 0.14
const RESULT_NUMBER_PULSE_SECONDS := 0.24
const RESULT_CAMERA_RETURN_SECONDS := 0.48
const TOMBSTONE_FALL_SECONDS := 0.45
const TOMBSTONE_IMPACT_SECONDS := 0.28

const REWARD_INTRO_SECONDS := 0.13
const REWARD_RATE_SECONDS := 0.38
const REWARD_OPERATOR_SECONDS := 0.16
const REWARD_STEPS_SECONDS := 0.57
const REWARD_SHARE_SECONDS := 0.27
const REWARD_TOTAL_SECONDS := 0.51
const REWARD_READ_SECONDS := 0.49
const REWARD_FLIGHT_SECONDS := 0.48

const REWARD_SEQUENCE_SECONDS := (
	REWARD_INTRO_SECONDS + REWARD_RATE_SECONDS + REWARD_OPERATOR_SECONDS + REWARD_STEPS_SECONDS
	+ REWARD_SHARE_SECONDS + REWARD_TOTAL_SECONDS + REWARD_READ_SECONDS + REWARD_FLIGHT_SECONDS
)
@export_range(0.1, 5.0, 0.05, "suffix:s") var turn_intro_seconds := DEFAULT_TURN_INTRO_SECONDS
@export_range(0.0, 5.0, 0.05, "suffix:s") var wheel_stop_hold := 1.0

func result_moves(result: Dictionary, correction: bool = false) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	if not correction:
		for action: Dictionary in result.get("actions", []):
			var amount := int(action.get("value", 0)) * int(action.get("sign", 0))
			if amount != 0:
				moves.append({"peer_id": int(action["peer_id"]), "slot": 0, "amount": amount})
	var super_choices: Dictionary = result.get("super_choices", {})
	for peer_id in result.get("super_users", []):
		moves.append({"peer_id": int(peer_id), "slot": 1, "amount": int(super_choices[peer_id])})
	return moves

func result_seconds(result: Dictionary, correction: bool = false) -> float:
	var reveal_seconds := 0.0 if correction else RESULT_CAMERA_LIFT_SECONDS + RESULT_REVEAL_SECONDS
	return (reveal_seconds + result_moves(result, correction).size() * (RESULT_CARD_MOVE_SECONDS + RESULT_CARD_HOLD_SECONDS)
		+ wheel_stop_hold + RESULT_NUMBER_PULSE_SECONDS + RESULT_CAMERA_RETURN_SECONDS)
