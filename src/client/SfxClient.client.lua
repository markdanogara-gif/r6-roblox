-- Loads the Sfx module as soon as the player joins, so every sound cue is preloaded before it's first
-- needed and cues sent by the server (grenade bounces, explosions, wall hits) are played from the start.
require(game:GetService("ReplicatedStorage"):WaitForChild("Sfx"))
