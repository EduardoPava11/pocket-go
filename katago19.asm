; KataGo's 19 x 19 network, 134 instructions. curve: read pictures through a curve; run3, run1: a 3 x 3 or 1 x 1 layer

curve M+0    22        run3  22 > 384 put X+0     ; first
curve V+0    19        run1  19 > 384 add X+0     ; first.numbers
curve X+0   384        run1 384 > 192 put M+0     ; 0.p
curve M+0   192        run3 192 > 192 put T+0     ; 0.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 0.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 0.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 0.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 0.q
curve X+0   384        run1 384 > 192 put M+0     ; 1.p
curve M+0   192        run3 192 > 192 put T+0     ; 1.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 1.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 1.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 1.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 1.q
curve X+0   384        run1 384 > 192 put M+0     ; 2.p
curve M+0   192        run3 192 > 128 put T+0     ; 2.0.1
                       run3 192 > 64  put T+132   ; 2.0.g
curve T+132  64 pool                              ; 2.0.g
curve V+0   130        run1 130 > 128 add T+0     ; 2.0.whole
curve T+0   128        run3 128 > 192 add M+0     ; 2.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 2.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 2.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 2.q
curve X+0   384        run1 384 > 192 put M+0     ; 3.p
curve M+0   192        run3 192 > 192 put T+0     ; 3.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 3.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 3.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 3.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 3.q
curve X+0   384        run1 384 > 192 put M+0     ; 4.p
curve M+0   192        run3 192 > 192 put T+0     ; 4.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 4.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 4.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 4.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 4.q
curve X+0   384        run1 384 > 192 put M+0     ; 5.p
curve M+0   192        run3 192 > 128 put T+0     ; 5.0.1
                       run3 192 > 64  put T+132   ; 5.0.g
curve T+132  64 pool                              ; 5.0.g
curve V+0   130        run1 130 > 128 add T+0     ; 5.0.whole
curve T+0   128        run3 128 > 192 add M+0     ; 5.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 5.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 5.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 5.q
curve X+0   384        run1 384 > 192 put M+0     ; 6.p
curve M+0   192        run3 192 > 192 put T+0     ; 6.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 6.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 6.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 6.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 6.q
curve X+0   384        run1 384 > 192 put M+0     ; 7.p
curve M+0   192        run3 192 > 192 put T+0     ; 7.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 7.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 7.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 7.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 7.q
curve X+0   384        run1 384 > 192 put M+0     ; 8.p
curve M+0   192        run3 192 > 128 put T+0     ; 8.0.1
                       run3 192 > 64  put T+132   ; 8.0.g
curve T+132  64 pool                              ; 8.0.g
curve V+0   130        run1 130 > 128 add T+0     ; 8.0.whole
curve T+0   128        run3 128 > 192 add M+0     ; 8.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 8.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 8.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 8.q
curve X+0   384        run1 384 > 192 put M+0     ; 9.p
curve M+0   192        run3 192 > 192 put T+0     ; 9.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 9.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 9.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 9.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 9.q
curve X+0   384        run1 384 > 192 put M+0     ; 10.p
curve M+0   192        run3 192 > 192 put T+0     ; 10.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 10.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 10.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 10.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 10.q
curve X+0   384        run1 384 > 192 put M+0     ; 11.p
curve M+0   192        run3 192 > 128 put T+0     ; 11.0.1
                       run3 192 > 64  put T+132   ; 11.0.g
curve T+132  64 pool                              ; 11.0.g
curve V+0   130        run1 130 > 128 add T+0     ; 11.0.whole
curve T+0   128        run3 128 > 192 add M+0     ; 11.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 11.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 11.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 11.q
curve X+0   384        run1 384 > 192 put M+0     ; 12.p
curve M+0   192        run3 192 > 192 put T+0     ; 12.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 12.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 12.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 12.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 12.q
curve X+0   384        run1 384 > 192 put M+0     ; 13.p
curve M+0   192        run3 192 > 192 put T+0     ; 13.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 13.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 13.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 13.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 13.q
curve X+0   384        run1 384 > 192 put M+0     ; 14.p
curve M+0   192        run3 192 > 128 put T+0     ; 14.0.1
                       run3 192 > 64  put T+132   ; 14.0.g
curve T+132  64 pool                              ; 14.0.g
curve V+0   130        run1 130 > 128 add T+0     ; 14.0.whole
curve T+0   128        run3 128 > 192 add M+0     ; 14.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 14.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 14.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 14.q
curve X+0   384        run1 384 > 192 put M+0     ; 15.p
curve M+0   192        run3 192 > 192 put T+0     ; 15.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 15.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 15.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 15.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 15.q
curve X+0   384        run1 384 > 192 put M+0     ; 16.p
curve M+0   192        run3 192 > 192 put T+0     ; 16.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 16.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 16.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 16.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 16.q
curve X+0   384        run1 384 > 192 put M+0     ; 17.p
curve M+0   192        run3 192 > 192 put T+0     ; 17.0.1
curve T+0   192        run3 192 > 192 add M+0     ; 17.0.2
curve M+0   192        run3 192 > 192 put T+0     ; 17.1.1
curve T+0   192        run3 192 > 192 add M+0     ; 17.1.2
curve M+0   192        run1 192 > 384 add X+0     ; 17.q
curve X+0   384        run1 384 > 144 put M+0     ; heads
curve M+48   48 pool                              ; pg
curve V+0   114        run1 114 > 48  add M+0     ; policy.whole
                       run1 114 > 1   put T+0     ; pass
curve M+0    48        run1  48 > 1   put T+6     ; policy
curve M+96   48 pool   run1  48 > 1   put T+12    ; owner
curve V+0    48        run1  48 > 128 put M+0     ; value.1
curve M+0   130        run1 130 > 5   put T+18    ; value.2
curve M+0   128        run1 128 > 5   add T+18    ; value.far
halt
