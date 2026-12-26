class_name WeightConfig
extends RefCounted
## Giới hạn trên (kg) MẶC ĐỊNH của từng hạng, theo luật MMA thống nhất.
## Giải đấu có giới hạn riêng thì truyền Dictionary khác vào FighterWeight.

const DEFAULT_LIMITS := {
	FighterProfile.WeightClass.FLYWEIGHT: 56.7,
	FighterProfile.WeightClass.BANTAMWEIGHT: 61.2,
	FighterProfile.WeightClass.FEATHERWEIGHT: 65.8,
	FighterProfile.WeightClass.LIGHTWEIGHT: 70.3,
	FighterProfile.WeightClass.WELTERWEIGHT: 77.1,
	FighterProfile.WeightClass.MIDDLEWEIGHT: 83.9,
	FighterProfile.WeightClass.LIGHT_HEAVYWEIGHT: 93.0,
	FighterProfile.WeightClass.HEAVYWEIGHT: 120.2,
}
