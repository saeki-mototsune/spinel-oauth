# Spinel constraints for spinel-oauth

spinel-oauth is written for [Spinel](https://github.com/matz/spinel), an
ahead-of-time Ruby compiler. The rules keep the numbers of CyberTrain's
`spikes/NOTES.md`, where each was found. A comment in the code cites a rule as
"NOTES.md rule N".

9. **Seed an empty container with its element type.** An empty Array is built
   as `Array.new(0) { "" }`, so its element type is known.

34. **One method name, one return type.** Two methods of the same name on
    unrelated classes whose return types differ can corrupt inference in a
    program that compiles both. The names here are distinctive: the `attempt_`,
    `callback_`, `grant_`, `profile_`, `provider_`, `request_` and `answer_`
    readers, `perform_oauth_request`. A provider's package keeps to the methods
    `Provider` has.

58. **A String made in the argument of `.new` is bound to a local first.** The
    generated `new` can collect before it roots its arguments.

62. **Read a String parameter through a new `to_s` local before byte methods.**
    Spinel's openssl package defines `getbyte`, and a program that sends over
    TLS requires it, so `text.getbyte(i)` on a boxed String would raise
    NoMethodError.

126. **The assertion helper asserts a nil-answering call's result after the
    call, never as its argument.** Upstream Spinel 2026.10.25 dropped such a
    call and its side effects.
