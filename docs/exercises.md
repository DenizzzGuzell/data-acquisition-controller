# Exercises

Try each prediction before opening the answer. All numerical answers refer to the register contract in this repository.

### 1. Batch three field changes

After reset, set ENABLE to 1, MODE to 2 and SAMPLE_DIV to 10. What values do get() and get_mirrored_value() return before update()? How many transfers have the three calls issued?

<details><summary>Answer</summary>

Desired is 0xA05 and mirrored is 0x100. No transfer has occurred. One frontdoor update is sufficient. A second update on this unchanged, nonvolatile register should issue no write.
</details>

### 2. Lose a pending change

Call MODE.set(2) immediately before a frontdoor CTRL read, then call update(). Does the requested mode survive?

<details><summary>Answer</summary>

The predicted read overwrites both copies with the observed state. No pending change remains. Save and reapply the intended value if the intervening read is required.
</details>

### 3. Predict a collision

Start with ERR_LOG = 0. A read completes while channel 3 first overflows. What are the next two read responses, including the colliding read?

<details><summary>Answer</summary>

The colliding read returns zero. The new event sets bit 3 after the clear. The next read returns 8 and clears it. See daq_collision_test.
</details>

### 4. Change the grant policy

Give both writers in the arbitration experiment equal priority. Which value remains under strict FIFO?

<details><summary>Answer</summary>

The early writer wins the tie. The later writer stores 77 last. Update the order and final-value expectations together when extending the test.
</details>

### 5. Sample the inputs late

Use normal mode with divisor 8. Change channel 2 just after edge 20. Which value contributes to RESULT[2]?

<details><summary>Answer</summary>

Channel 2 samples at edge 24. The new value contributes if stable at that edge. Extend the functional sequence with a parallel input-driving thread and drive only on falling edges.
</details>

### 6. Find a coverage hole

Why can the random test leave legal mode-by-divider bins empty even with a large seed sweep?

<details><summary>Answer</summary>

The stimulus profiles restrict modes 1 and 2 more than the hardware does. Add directed legal combinations outside the profiles. Keep truly illegal requests in the negative suite and observe PSLVERR.
</details>
