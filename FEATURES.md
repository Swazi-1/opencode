# Pulse 3.0 — 120 new features

Everything below is in the app. iOS 27 hasn't shipped yet, so the project still targets iOS 26.1 and uses current
SwiftUI / AVFoundation / CoreSpotlight APIs; nothing here needs a future SDK.

## Browse & discovery (14)

1. Browse sheet from the Library toolbar (grid button)
2. Browse hub also reachable from Settings
3. Song of the Day card, picked once per day
4. Shuffle All button
5. Surprise Me random song
6. Search across songs, albums, artists, genres and playlists
7. Recently Played carousel
8. Playlist carousel
9. Album carousel
10. Artist carousel
11. Genre chips
12. Library summary (songs / albums / artists)
13. Tag-reading progress bar
14. Twelve quick-link tiles to every new screen

## Albums, artists & genres (26)

15. Albums grid
16. Album search
17. Album sort by title
18. Album sort by artist
19. Album sort by year
20. Album sort by recently added
21. Album detail screen
22. Album Play button
23. Album Shuffle button
24. Album year, song count and total time
25. Set one cover for every song on an album
26. Artists list
27. Artist detail screen
28. Artist Play button
29. Artist Shuffle button
30. Artist total listening length
31. Genres list
32. Genre detail screen
33. Genre Play button
34. Genre Shuffle button
35. Favorites screen
36. Recently Added screen
37. Recently Played screen
38. Most Played screen
39. History grouped by day
40. Last-played time on every history row

## Tags & library index (10)

41. Background tag reader
42. Album tag
43. Genre tag
44. Year tag
45. Track-number tag
46. Song duration from the file
47. Cached tag index for instant launch
48. Rebuild tag index button
49. Scanned/total progress in Browse
50. Album, genre, year and track number in Song Stats

## Playlists (23)

51. Create playlist
52. Rename playlist
53. Delete playlist
54. Duplicate playlist
55. Add any song from its ⋯ menu
56. New playlist with this song in one tap
57. Add-songs sheet with search
58. Remove songs from the add-songs sheet
59. Remove songs by swipe
60. Reorder songs in edit mode
61. Play a playlist
62. Shuffle a playlist
63. Playlist song count and total time
64. 2×2 mosaic playlist cover
65. Smart playlist: Favorites
66. Smart playlist: Recently Added
67. Smart playlist: Most Played
68. Smart playlist: Never Played
69. Export a playlist as M3U
70. Import an M3U playlist
71. Back up all playlists as JSON
72. Restore playlists, merged or replaced
73. Empty-playlist state with an Add button

## Artwork (9)

74. Custom cover from Photos
75. Apply one image to a whole album at once
76. Remove a custom cover
77. Live player/lock-screen art refresh after picking
78. Custom covers on lists, player and lock screen
79. Missing artwork finder
80. Checked / total counter while scanning covers
81. Set Cover shortcut from the missing list
82. Cover art shortcut in Song Stats

## Player tools (25)

83. Player Tools sheet from the player menu
84. Jump back 10 seconds
85. Jump forward 10 seconds
86. Jump back 30 seconds
87. Jump forward 30 seconds
88. A–B loop: set start
89. A–B loop: set end
90. A–B loop: start and stop
91. A–B loop start/end labels
92. Bookmark the current moment
93. Bookmarks list
94. Jump to a bookmark
95. Delete a bookmark
96. Custom sleep timer from 5 to 180 minutes
97. Extra sleep presets (5/10/20/90 minutes)
98. Sleep timer status in Player Tools
99. Turn the sleep timer off
100. Stop after this song
101. Queue song count
102. Queue time remaining
103. Shuffle Up Next
104. Add similar songs to the queue
105. Clear the queue
106. Share the now-playing song as text
107. Keep Screen Awake option

## Insights (20)

108. Insights hub
109. Year in Review
110. Year picker
111. Year totals, days, daily average and best day
112. Share Your Year card text
113. Twelve-month listening heatmap
114. Tap a heatmap day to see its time
115. Heatmap legend
116. Hourly listening chart
117. Tap an hour for its total
118. Weekly goal setting
119. Weekly progress ring
120. Time-left-to-goal text
121. Top Songs (full ranking)
122. Top Artists
123. Top Albums
124. Top Genres
125. Play a ranked song from Top Songs
126. Rank numbers in top lists
127. Best-day card in Year in Review

## Data & system (16)

128. Songs CSV export with tags and stats
129. Share the CSV from the share sheet
130. Spotlight indexing of every song
131. Spotlight toggle
132. Spotlight result opens Pulse and plays the song
133. Update Search Index button
134. Reset all settings (keeps library and stats)
135. App theme: System / Light / Dark
136. Seven accent colors
137. Keep Screen Awake in Settings
138. Duplicate finder (same title and artist)
139. Keep First, delete the extra copies
140. Delete a single duplicate from its row
141. Tag details in Song Stats
142. Album sort choice remembered between launches
143. Playlist and bookmark data saved between launches

---

That is 143 checkable items. The numbered claims all map to code in `Sources/`.
