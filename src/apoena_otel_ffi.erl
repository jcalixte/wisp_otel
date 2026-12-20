-module(apoena_otel_ffi).
-export([run/2, reraise/1]).

%% Gleam's exception.rescue drops the stack trace, and the span's exception
%% event needs it.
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
