" @keywords formattedtext formatted text sap.m html vbox
" @summary The control can be used for embedding formatted HTML text into your application.
" @origin sap.m.sample.FormattedText - https://sdk.openui5.org/entity/sap.m.FormattedText/sample/sap.m.sample.FormattedText (status: reviewed - read against the original, not run)
CLASS /z2ui5/cl_smpc_app_154 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    DATA html TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_154 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`

        )->ele( `VBox`
            )->a( n = `class` v = `sapUiMediumMargin`
            )->tag( `FormattedText`
                )->a( n = `htmlText` v = client->_bind( html ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD model_init.

    html = `<h3>subheader</h3><p>link: <a href="//www.sap.com" style="color:green; font-weight:600;">link to sap.com</a> - links open in a new window.</p><p>paragraph: <str` &&
           `ong>strong</strong> and <em>emphasized</em>.</p><p>list:</p><ul><li>list item 1</li><li>list item 2<ul><li>sub item 1</li><li>sub item 2</li></ul></li></ul><p>p` &&
           `re:</p><pre>abc    def    ghi</pre><p>code: <code>var el = document.getElementById("myId");</code></p><p>cite: <cite>a reference to a source</cite></p><dl><dt>d` &&
           `efinition:</dt><dd>definition list of terms and descriptions</dd>`.

  ENDMETHOD.

ENDCLASS.
