class_name LuckyBox
extends RefCounted
## "?" box contents by race position (Mario Kart style)

## column order of WEIGHTS
const ITEMS := [PickupField.Item.OIL, PickupField.Item.SHIELD, PickupField.Item.GLOVE,
	PickupField.Item.TURBO, PickupField.Item.ROCKET, PickupField.Item.SPLAT,
	PickupField.Item.SMOKE, PickupField.Item.TRIPLE]
## rows: leader, chasers, middle, back; each sums to 100
const WEIGHTS := [
	[26, 32, 20, 8, 0, 0, 14, 0],
	[6, 8, 22, 14, 32, 10, 8, 0],
	[8, 10, 18, 24, 20, 14, 4, 2],
	[2, 4, 8, 40, 14, 18, 0, 14],
]
## (place-1)/(cars-1) cut-offs; only place 1 is leader
const CHASE := 0.3
const MIDDLE := 0.7


## place 1 = leading
static func roll(place: int, count: int, rng: RandomNumberGenerator) -> int:
	var w: Array = WEIGHTS[band(place, count)]
	var total := 0
	for x in w:
		total += x
	var r := rng.randi_range(0, total - 1)
	for k in w.size():
		r -= w[k]
		if r < 0:
			return ITEMS[k]
	return ITEMS[0]


static func band(place: int, count: int) -> int:
	if place <= 1:
		return 0
	var f := float(place - 1) / maxf(1.0, count - 1.0)
	if f <= CHASE:
		return 1
	return 2 if f < MIDDLE else 3


## roulette spin, seconds
const ROLL_TIME := 1.2
const ROLL_FIRST := 0.04  ## seconds
const ROLL_SLOWER := 0.012  ## seconds added per picture


## item shown `elapsed` seconds after pick-up
static func roulette_item(elapsed: float, final_item: int) -> int:
	if elapsed >= ROLL_TIME:
		return final_item
	var k := 0
	var t := ROLL_FIRST
	while t <= elapsed:
		k += 1
		t += ROLL_FIRST + ROLL_SLOWER * k
	# count back so the stop lands on the result
	var steps := 0
	t = ROLL_FIRST
	while t <= ROLL_TIME:
		steps += 1
		t += ROLL_FIRST + ROLL_SLOWER * steps
	var n := ITEMS.size()
	var final_k := maxi(ITEMS.find(final_item), 0)
	return ITEMS[posmod(final_k - (steps - k) - 1, n)]
