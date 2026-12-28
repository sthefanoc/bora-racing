class_name CareerCup extends Resource
## A row of events. Winning the last one wins the cup.
##
## To add one, make a file like [code]practice_cup.tres[/code] and put it into
## [constant CareerEvents.CUPS].

## Identifies the cup in the save file, so do not change it later.
@export var id: StringName
## The name that players see.
@export var title := ""
## In the order in which they are driven.
@export var events: Array[CareerEvent] = []
