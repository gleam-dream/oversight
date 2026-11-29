-module(sso_portal_test_ffi).
-export([bound_locally/1, listening_sockets/0]).

%% Whether any TCP socket of this node, listening or connected, has Port as
%% its local port.
bound_locally(Port) ->
    lists:any(
        fun(Socket) ->
            case inet:sockname(Socket) of
                {ok, {_, Port}} -> true;
                _ -> false
            end
        end,
        [S || S <- erlang:ports(), erlang:port_info(S, name) =:= {name, "tcp_inet"}]
    ) orelse lists:any(
        fun(Socket) ->
            case socket:sockname(Socket) of
                {ok, #{port := Port}} -> true;
                _ -> false
            end
        end,
        socket:which_sockets(tcp)
    ).

%% How many TCP sockets of this node are bound and not connected: listeners.
listening_sockets() ->
    length([S || S <- erlang:ports(),
                 erlang:port_info(S, name) =:= {name, "tcp_inet"},
                 element(1, inet:sockname(S)) =:= ok,
                 element(1, inet:peername(S)) =:= error]).
