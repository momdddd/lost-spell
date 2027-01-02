extends RefCounted
## What the cauldron can become. Every night asks for one recipe, the book of
## recipes (ui/tome.gd) tells where its parts grow. The gift of a brew lasts
## until dawn and follows from the recipe alone, so nothing else is sent.
const Wilds := preload("res://world/wilds.gd")
enum Brew { MOON, HUSH, SWIFT, DEEP, LATE, SLICK, OWL, AIM }
## parts: sorts of items/ingredient.gd beside the mushroom every brew begins with.
const LIST := [
	{"name":"Лунный отвар","parts":[1,2],"gift":"Греет изнутри. Больше ничего не делает","tale":"Первое, чему учат в школе. Второму не учат: мало кто возвращается."},
	{"name":"Кисель тихих пяток","parts":[4,3,7],"gift":"Монстр замечает вас с куда меньшего расстояния","tale":"Не жевать. Он этого не любит и может пискнуть."},
	{"name":"Суп скорохода","parts":[6,2,5],"gift":"Все ходят и бегают заметно быстрее","tale":"Есть быстро. Он уходит из тарелки."},
	{"name":"Бездонная похлёбка","parts":[1,8,6],"gift":"Мана у всех возвращается вдвое быстрее","tale":"Ложку держать крепко. Дно искали трое, нашли одну шляпу."},
	{"name":"Настой долгой ночи","parts":[7,1,3],"gift":"Рассвет опоздает на полторы минуты","tale":"Солнце обещало не сердиться."},
	{"name":"Мазь скользкой спины","parts":[5,4,2],"gift":"Из лап и зубов вырываешься вдвое быстрее","tale":"Внутрь. Да, мазь. Да, внутрь."},
	{"name":"Уха зоркой совы","parts":[8,7,2],"gift":"В темноте видно дальше","tale":"Сова в рецепт не входит. Сова следит, чтобы мешали."},
	{"name":"Компот меткой руки","parts":[3,6,8],"gift":"Камешек снова в руке через две секунды","tale":"Косточки не глотать, пригодятся."},
]
## About every sort in the book.
const TALES := [
	"Растёт прямо в лагере, у бревна. Светится, чтобы не наступили.",
	"Не тает, даже если дышать. Особенно если дышать.",
	"Цветёт там, где кто-то перепутал заклинания.",
	"Ворчит, когда выдёргивают. Извинись, и станет ворчать тише.",
	"Тянется бесконечно. Хозяйка балки не против: она считает это наживкой.",
	"Молочный. Взрослый не поместился бы в лес.",
	"Щёлкает, если потрясти. Не тряси.",
	"Одно перо Ночницы. Остальные она пересчитает утром.",
	"Смотрит в ответ. В котле моргает ещё минуту."]
const LATE := 90.
## Seconds more until dawn on a night with a long way to the parts.
const WIDE := 240.
const QUIET := .6
const PACE := 1.13
const SEE := 1.5

static func parts(n: int) -> Array:
	return [0]+LIST[n].parts

## The place where this sort grows, -1 for the mushroom from the camp.
static func site(sort: int) -> int:
	return sort-1
