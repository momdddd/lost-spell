extends RefCounted
## The night of the day: one and the same for everybody until midnight, with
## the same map, places, oddities and guests. Nothing is asked from a server,
## the number of the day is enough. The best time is kept in the journal.
const Maps := preload("res://world/maps.gd")
const LEVEL := preload("res://world/difficulty.gd").NORMAL

## Days since 1970 by the clock on the wall.
static func today() -> int:
	return of(Time.get_date_dict_from_system())

static func of(date: Dictionary) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year":date.year,"month":date.month,"day":date.day,"hour":0,"minute":0,"second":0}))/86400

static func seed_of(day: int) -> int:
	return hash("LOST SPELL %d" % day)

## Every map comes once in three days.
static func place_of(day: int) -> int:
	return day%Maps.LIST.size()
