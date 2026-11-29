-module(sso_portal_test_ffi).
-export([bound_locally/1]).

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
