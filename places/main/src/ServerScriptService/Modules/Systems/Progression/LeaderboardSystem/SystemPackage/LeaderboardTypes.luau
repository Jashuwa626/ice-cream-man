--!strict

export type Stat = "RunnerWins" | "DriverWins" | "Knockouts"

export type Entry = { UserId: number, Name: string, Score: number }

local Module = {}

Module.Stats = { "RunnerWins", "DriverWins", "Knockouts" } :: { Stat }
Module.Size = 8

return Module
