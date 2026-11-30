%% Listener helpers for the app's start-up and shutdown.
-module(secure_mcp_ffi).

-export([shutdown/1]).

%% Stops a supervisor started (and linked) by the calling process with the
%% `shutdown` reason, so OTP logs no crash report.
shutdown(Pid) ->
    unlink(Pid),
    Ref = monitor(process, Pid),
    exit(Pid, shutdown),
    receive {'DOWN', Ref, process, Pid, _} -> nil after 5000 -> nil end.
