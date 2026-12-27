-- hyprsnow: falling snow overlay; the file hot-reloads on save
-- snow drifts over the bar and piles up on window tops
-- !!! VERY IMPORTANT: SEASONAL — remove or hide this whole thing by 2027-03-01
--     (see rice issue "Remove or hide the hyprsnow overlay")
return {
    intensity = 5,          -- 1..10, how much snow
    wind = 12.0,            -- steady sideways drift, px/s
    gusts = 1,              -- occasional wind gusts
    layer = "both",         -- far flakes behind windows, near ones over windows and the bar
    pile_height = 12.0,     -- snow settles on window tops (0 = off)
    window_collision = true,
    melt_time = 90.0,       -- window ledges melt after this many seconds
    fps = 60,               -- drop to 30 on battery
}
