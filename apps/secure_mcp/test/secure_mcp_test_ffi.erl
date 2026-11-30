-module(secure_mcp_test_ffi).
-export([listening_sockets/0]).

%% How many TCP sockets of this node are bound and not connected: listeners.
listening_sockets() ->
    length([S || S <- erlang:ports(),
                 erlang:port_info(S, name) =:= {name, "tcp_inet"},
                 element(1, inet:sockname(S)) =:= ok,
                 element(1, inet:peername(S)) =:= error]).
