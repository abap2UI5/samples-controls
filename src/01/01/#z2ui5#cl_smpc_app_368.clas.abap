" @keywords input sap.m inputpassword verticallayout label
" @summary To make sure the password is not shown as clear text you set the 'type' of an input control to 'Password'.
" @origin sap.m.sample.InputPassword - https://sdk.openui5.org/entity/sap.m.Input/sample/sap.m.sample.InputPassword (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_368 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_368 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns:l`   v = `sap.ui.layout`

        )->ele( n = `VerticalLayout` ns = `l`
            )->a( n = `class` v = `sapUiContentPadding`
            )->a( n = `width` v = `100%`

            )->tag( `Label`
                )->a( n = `text`     v = `Password`
                )->a( n = `labelFor` v = `passwordInput`
            )->tag( `Input`
                )->a( n = `id`          v = `passwordInput`
                )->a( n = `type`        v = `Password`
                )->a( n = `placeholder` v = `Enter password` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
