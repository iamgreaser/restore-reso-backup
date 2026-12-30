I'm removing this huge comment from the code and leaving a note here.

Basically, paths are separated with a backslash, except when they're separated by a forwardslash.

    // Stuff in the "Workspaces\" subdirectory needs to be skipped until I can make sense of this kludge.
    // Or is it the "Workspaces/" subdirectory?
    // Either way, I don't want to have to deal with this right now. I need stuff in the inventory dealt with first.
    // And the two slightly different timestamp formats is an absolute blight and I have to deal with it anyway, so I don't want to also have to deal with the inconsistent path separators.
    // - "Workspaces\Private\RadiantDash\TopBar" (2024-06-02T03:51:42.036595Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2024-06-02T03:51:42.4189508Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2024-06-02T03:58:26.941+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-13T08:06:08.727858Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-13T08:07:25.7874431Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:33:20.202+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:36:48.017+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:44:36.892236Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:52:08.152+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:54:12.282+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:56:52.877+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:57:58.822+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:01:06.3852306Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:09:44.1127856Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:18:33.192+00:00)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T21:58:13.1328865Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T00:03:39.5704729Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T06:01:12.8989002Z)
    // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T07:40:46.061903Z)
    // - "Workspaces\Private\RadiantDash\Screens" (2025-08-17T07:44:46.9070025Z)
    // - "Workspaces\Private\RadiantDash\Screens" (2025-08-17T08:09:33.213+00:00)
    //
    // Also there are some null paths that I don't want to touch right now. I think those are objects sent in messages.
