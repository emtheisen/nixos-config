import io
from typing import Any

from ipykernel.kernelbase import Kernel
from lupa import LuaError, LuaRuntime


class LuaJupyterKernel(Kernel):
    implementation = "lua_kernel"
    implementation_version = "1.0"
    language = "lua"
    language_version = "5.5"
    language_info = {
        "name": "lua",
        "mimetype": "text/x-lua",
        "file_extension": ".lua",
    }
    banner = "Lua 5.5 Jupyter Kernel"

    def __init__(self, **kwargs: Any) -> None:
        super().__init__(**kwargs)
        self._out = io.StringIO()
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        lua_globals = self.lua.globals()
        lua_globals["print"] = self._lua_print
        lua_globals["display_html"] = self._lua_display_html
        lua_globals["display_svg"] = self._lua_display_svg

    def _lua_print(self, *args: Any) -> None:
        self._out.write("\t".join(str(a) for a in args) + "\n")

    def _lua_display_html(self, html: Any) -> None:
        self.send_response(
            self.iopub_socket,
            "display_data",
            {"data": {"text/html": str(html)}, "metadata": {}},
        )

    def _lua_display_svg(self, svg: Any) -> None:
        self.send_response(
            self.iopub_socket,
            "display_data",
            {"data": {"image/svg+xml": str(svg)}, "metadata": {}},
        )

    def do_execute(
        self,
        code: str,
        silent: bool,
        store_history: bool = True,
        user_expressions: dict[str, Any] | None = None,
        allow_stdin: bool = False,
        *,
        cell_meta: dict[str, Any] | None = None,
        cell_id: str | None = None,
    ) -> dict[str, Any]:
        self._out = io.StringIO()
        stripped = code.strip()
        if not stripped:
            return {
                "status": "ok",
                "execution_count": self.execution_count,
                "payload": [],
                "user_expressions": {},
            }

        try:
            try:
                result = self.lua.eval(stripped)
            except LuaError:
                self.lua.execute(stripped)
                result = None

            stdout = self._out.getvalue()
            if not silent:
                if stdout:
                    self.send_response(
                        self.iopub_socket, "stream", {"name": "stdout", "text": stdout}
                    )
                if result is not None:
                    self.send_response(
                        self.iopub_socket,
                        "execute_result",
                        {
                            "execution_count": self.execution_count,
                            "data": {
                                "text/plain": repr(result)
                                if isinstance(result, str)
                                else str(result)
                            },
                            "metadata": {},
                        },
                    )
            return {
                "status": "ok",
                "execution_count": self.execution_count,
                "payload": [],
                "user_expressions": {},
            }
        except Exception as exc:
            if not silent:
                self.send_response(
                    self.iopub_socket,
                    "error",
                    {
                        "ename": type(exc).__name__,
                        "evalue": str(exc),
                        "traceback": [str(exc)],
                    },
                )
            return {
                "status": "error",
                "ename": type(exc).__name__,
                "evalue": str(exc),
                "traceback": [str(exc)],
            }


if __name__ == "__main__":
    from ipykernel.kernelapp import IPKernelApp

    IPKernelApp.launch_instance(kernel_class=LuaJupyterKernel)
