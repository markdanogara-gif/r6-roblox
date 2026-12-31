# Publishing

**Never publish without Mark's yes.** Each publish now reaches real players.

**The game:** "Defuse or Die" since 31 December (before that "SiegeBlox: Operation Eclipse", and "Siegeblox Beta" until 27 December), public since 30 December for age-checked players 16 and over, on the Roblox account signed in to Studio on the desktop. Studio still lists its place as "loganmclaughlin123's Place: 12262026_1".

**Getting a change to players**
1. Merge with Mark's yes, pull, and let Rojo sync into that place. See [[Git and Rojo]].
2. If Umbra changed, import it by hand. See [[Umbra Build]].
3. File > Publish to Roblox from that place. Window > Activity History shows each publish.

**Settings**

- Creator Hub → Audience → Advanced settings → Console enabled for v15. Default proximity voice disabled for the separate team mic. Public release is separate under Manage audience. The 2:53 PM build removes visible blood and protects downed players. Released from Studio's File > Manage Audience, which asks two questions (16+ and 18+ content, both answered No). The long content form isn't needed there; its "Realistic" reactions answer always gives 18+.
- "Allow Mesh / Image APIs" is under Experience Settings > Security. Activity History shows it was turned on on 26 December. Without it, guns and Umbra's models fall back to simple shapes. It needs a verified owner.
- Lighting > LightingStyle should be Realistic, set by hand.
- Name, icon and thumbnail are under File > Manage Audience > Edit game details. Shooter genre and a tactical game description were entered for ratings. Genre can change only every 3 months. Art is in `tools/launch-art`.
- Roblox's AI training on the game's data was turned off.

**Playing and inviting**
- A private game isn't in search or on the profile. Open it from the Creator Dashboard, signed in as the owner.
- File > Manage Audience > Invite early testers, up to 10 friends.
- Umbra's first load takes about 25 seconds.

**Going public** needs an age check and Roblox's content questions, and starts limited to players 16 and over and trusted friends.

Name research: another Roblox game is called Siegeblox. Also taken: RoSiege, Operations: Siege, Siege Mentality, Breachpoint, Project Breach.
