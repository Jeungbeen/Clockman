# Clockman.lua

to add a ping to the queue add 
```lua
{clockman = true, overwritable = boolean}
```
 to your pings
 
 &nbsp;

 for example:
 
```lua
pings.changeOutfit({clockman = true}, currentOutfit)
```

## overwritable parameter
overwritable is optional and defaults to true
\
it removes already existing copies of the same ping in the queue when it is called, not optimal for data pinging
\
-> set 
overwritable = false
 for pinging large amounts of data over
