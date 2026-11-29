%% Supervision helpers for the composition root.
-module(payout_desk_ffi).

-export([shutdown/1]).

%% Stops a linked supervisor the way its parent would, without taking the
%% caller down with it.
shutdown(Pid) ->
    unlink(Pid),
    Ref = monitor(process, Pid),
    exit(Pid, shutdown),
    receive
        {'DOWN', Ref, process, Pid, _} -> nil
    after 10000 ->
        exit(Pid, kill),
        nil
    end.
