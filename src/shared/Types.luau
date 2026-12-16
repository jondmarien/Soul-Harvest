--!strict
export type Kind = "Normal" | "Elite" | "Shop" | "Mystery" | "Boss"
export type NodeInfo = { id: number, stage: number, kind: Kind, next: { number } }
export type Map = { { NodeInfo } }
export type VoteState = {
	voteId: number,
	stage: number,
	options: { NodeInfo },
	votes: { [number]: { number } },
	endsAt: number,
	result: number?,
	current: number,
}
export type Phase = "Stage" | "Interlude" | "Vote" | "Shop" | "Event" | "Boss" | "Results"
export type RunState = {
	phase: Phase,
	stage: number,
	totalStages: number,
	nodeKind: Kind,
	timeLeft: number,
	seed: number,
	gold: number,
	rerolls: number,
	alive: boolean,
	health: number,
	maxHealth: number,
	event: string,
	bossHP: number,
	burstIn: number,
	canReroll: boolean,
}
export type Results = {
	victory: boolean,
	stagesCleared: number,
	time: number,
	level: number,
	gold: number,
	seed: number,
	-- True only for players the run tracked as fighters, which is exactly what the
	-- Return remote requires. Spectators who joined after the run started never get
	-- a fighter record, so the client hides the button rather than offering one the
	-- server would always reject.
	canReturn: boolean,
}
export type ShopState = {
	visitId: number,
	offers: { { itemId: string, price: number, remaining: number } },
	endsAt: number,
	ready: { number },
}
return table.freeze({})
