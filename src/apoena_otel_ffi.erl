-module(apoena_otel_ffi).
-export([run/2, reraise/1]).

%% Gleam's exception.rescue drops the stacktrace, which is what makes the
%% span's exception event useful.
run(Handler, SpanCtx) ->
    try
        {ok, Handler()}
    catch
        Class:Reason:Stacktrace ->
            otel_span:record_exception(SpanCtx, Class, Reason, Stacktrace, #{}),
            {error, {Class, Reason, Stacktrace}}
    end.

reraise({Class, Reason, Stacktrace}) ->
    erlang:raise(Class, Reason, Stacktrace).
