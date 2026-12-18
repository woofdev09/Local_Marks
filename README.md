# Custom Local Marks

Put symbols above the heads of raid/party members. Only you can see them.
Draw your own marks on a 15x15 grid and share designs and raid marks with other Local Marks users through chat.

Derived from the local-marker feature of Mazrim Raid Frames (MIT licence, see [LICENSE.txt](LICENSE.txt)).

## Install

**With the Classic Addon Manager:** search for *Custom Local Marks* and install.

**By hand:**
1. Copy the `Local_Marks` folder into `Documents/AAClassic/Addon/`
2. Add the line `Local_Marks` to `Addon/addons.txt`
3. Restart the game. The folder name must stay exactly `Local_Marks`.

Optional: install the **ChatBus** addon too. The game gives chat to only one addon at a time, so without it Local Marks and another addon that reads chat can take chat from each other. When ChatBus is installed, Local Marks reads chat through it; when it isn't, Local Marks hooks chat itself as before.

Your settings and drawn marks are saved in `Local_Marks/.data/settings.txt` (not the shared `addon_settings` file). Keep the `.data` folder when you update. If you replace the whole folder, copy `settings.txt` across first. When `settings.txt` is blank, settings from older versions are copied over from `addon_settings` automatically.

## Use

- Click the small **Marks** button (drag it anywhere), or type `marks` in chat.
- Target a player, then click a mark in the panel.
- **Clear target** / **Clear all** remove marks. **Higher** / **Lower** move all marks up or down. The **Mark size** bar resizes all marks (50% to 250%): click a segment, drag across it, or scroll over it.
- Marks work on raid/party members, and on anyone while you have them targeted.
- Marks last until you reload the UI or leave; they are not saved between sessions.
- The panel shows 5 rows of marks; scroll the mouse wheel over the grid to move one row at a time (a thin bar on the right appears once you have more than fits). The Draw and Share windows scroll the same way.
- Marks on raid/party members follow them by name. If you mark someone in your group who is out of render range, it waits and appears once they come into view.
- To mark a group member who is out of view, type a raid marks message in raid or party chat, e.g. `LM1;1/1;Bob=sk;Sue=he` (codes are listed under *Share* below). It replaces the marks of everyone with Local Marks who sees it, yours included, so list every mark you want to keep.

## Draw your own mark

- Click **Draw...** in the panel (or type `marks draw`).
- Drawn marks use a 15x15 grid, so they can be bigger than the built-in 11x11 marks. They sit centred over the player and grow upward.
- Pick a colour on the right, then click cells to paint them. Hold Shift and move the mouse over cells to paint quickly. **Erase** clears cells.
- Click a mark under *Load a mark to edit or copy* to start from it. Loading one of your own drawn marks lets you change it (Save overwrites it). Loading a built-in mark makes a copy.
- Type a name (up to 10 characters) and click **Save**. Names must be unique and can't be a built-in mark's name.
- **Delete** removes the drawn mark you have loaded (click it twice to confirm).
- Up to 100 drawn marks.

## Share with other Local Marks users

Add-ons can't send chat or use the clipboard, so Local Marks gives you a message to paste into chat yourself (raid, party, whisper...). Everyone with Local Marks who sees the message reacts to it. Players without the add-on just see the text.

Click **Share...** in the panel (or type `marks share`), then:

- **Share design**: pick one of your drawn marks first. Gives `LM1;d;Shield;00hh3...`. Others get a popup with a preview and can Save it (or Replace their mark with the same name). Very colourful, large drawings can be too complex to fit in one chat message; you'll be told if so.
- **Share raid marks**: your marks on raid/party members by name: `LM1;1/1;Bob=sk;Sue=Shield`. Receivers' Local Marks are **replaced** with yours (part 1 clears theirs first). With no marks it clears everyone's. Long lists are split into parts (`LM1;1/2`, `LM1;2/2`): use `<` `>` and send them all, in order. Marks on group members who are out of view are included too.

Click the text box, press Ctrl+A then Ctrl+C, and paste it into chat.

- Raid marks are only accepted from someone in your raid/party, and only applied to players in your raid/party.
- A raid marks message sets the marks for the whole group in one go, including yourself: when you paste one, your own marks are replaced the same way as everyone else's (even with Receive shared off). Your own design messages work too (paste one to yourself to save it).
- **Receive shared: ON/OFF** in the panel turns receiving designs and raid marks on or off.
- You can type raid marks by hand: `LM1;1/1;Name=code;Name=code`
  Built-in codes: `st` star, `he` heart, `di` diamond, `cr` cross, `ci` circle, `tr` triangle, `cw` crown, `sk` skull, `al` alert, `bo` bolt, `rv` revive, `bp` butterfly_pink, `bu` butterfly_white, `bk` butterfly_black, `rb` rainbow. A drawn mark uses its name, with spaces written as `_`.
- If you don't have the named mark, you get a chat note saying which one is missing.

## Troubleshooting

- Type `marks debug` in chat: every chat line the add-on sees is echoed, so you can check a shared message arrives whole. It also says whether chat comes through ChatBus or the game's own chat hook. Type it again to turn it off.
- If `marks` or shared messages stop working while another chat add-on is installed, install ChatBus (see *Install*) so both can read chat.
- Type `marks native` with a raid member targeted to test the game's own overhead sign 4 through `SetOverHeadMarker("teamN", 4)` (on `api.Unit` or `X2Unit`). You must be raid leader. It reads the sign back about a second later and reports in chat. Running it again on the same person removes the sign.
- Native game raid marks are not included (add-ons can't set them, and the game already shows them to your raid).

## Add a built-in mark by hand

Open `main.lua`, copy one entry in the `BUILTIN` list and change it.
`shape` = up to 11 rows of 11 characters, `.` is empty.
One colour: fill with `#` and set `colour={r,g,b}` (0 to 1).
Several colours: use letters and set `palette=...` (see `RAINBOW` at the top of the file: each letter is a colour, e.g. `r` = red, `o` = orange).
