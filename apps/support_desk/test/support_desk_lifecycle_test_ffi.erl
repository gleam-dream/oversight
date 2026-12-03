-module(support_desk_lifecycle_test_ffi).
-export([linked_processes/0]).

%% Inspect ownership links, never global process counts or private actor state.
linked_processes() ->
    {links, Links} = process_info(self(), links),
    [Pid || Pid <- Links, is_pid(Pid)].
