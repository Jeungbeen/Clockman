# Clockman.lua

to add a ping to the queue add 
```lua
{clockman = true} or {clockman = true, overwritable = boolean}
```
 to your pings
 
 &nbsp;

 example:
 
```lua
pings.changeOutfit({clockman = true}, currentOutfit)
```
 &nbsp;
 
## overwritable parameter
overwritable is optional and defaults to true
\
\
it removes already existing copies of the same ping in the queue when it is called, not optimal for data pinging
\
\
→ set overwritable = false for pinging large amounts of data over

 &nbsp;
 
  example:
 
```lua
pings.uploadChunk({clockman = true, overwritable = false}, chunk, id)
```
