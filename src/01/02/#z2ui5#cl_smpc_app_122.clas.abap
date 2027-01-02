" @keywords icon sap.ui.core font gallery html hbox flexitemdata
" @summary Built with an embedded font, icons scale well, and can be altered with CSS. They can also fire a press event. See the Icon Explorer for more icons.
" @origin sap.ui.core.sample.Icon - https://sdk.openui5.org/entity/sap.ui.core.Icon/sample/sap.ui.core.sample.Icon (evidence: live 2026-11-15 - part of a collective run)
CLASS /z2ui5/cl_smpc_app_122 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_122 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp1 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp1.
    INSERT `MESSAGE_TOAST` INTO TABLE temp1.
    INSERT `show` INTO TABLE temp1.
    INSERT `Over budget!` INTO TABLE temp1.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:core` v = `sap.ui.core`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->a( n = `xmlns`      v = `sap.m`

        " the sample's style.css, injected via a core:HTML content attribute
        " (see CAPABILITIES.md) - the five size classes the Icons below carry,
        " including the <600px media query, verbatim. Literal braces are escaped
        " \{ \} in a backtick literal: the XMLView parser reads an unescaped
        " brace as a binding
        )->tag( n = `HTML` ns = `core`
            )->a( n = `content` v = `<style>` &&
                                    `.size1\{font-size:1.5rem\}` &&
                                    `.size2\{font-size:2.5rem\}` &&
                                    `.size3\{font-size:5rem\}` &&
                                    `.size4\{font-size:7.5rem\}` &&
                                    `.size5\{font-size:10rem\}` &&
                                    `@media (max-width:599px)\{` &&
                                    `.size1\{font-size:1rem\}` &&
                                    `.size2\{font-size:2rem\}` &&
                                    `.size3\{font-size:3rem\}` &&
                                    `.size4\{font-size:4rem\}` &&
                                    `.size5\{font-size:5rem\}\}` &&
                                    `</style>`

        )->ele( `HBox`
            )->a( n = `class` v = `sapUiSmallMargin`

            )->ele( n = `Icon` ns = `core`
                )->a( n = `src`   v = `sap-icon://syringe`
                )->a( n = `class` v = `size1`
                )->a( n = `color` v = `#031E48`
                )->ele( n = `layoutData` ns = `core`
                    )->tag( `FlexItemData`
                        )->a( n = `growFactor` v = `1`

                )->end(
            )->end(

            )->ele( n = `Icon` ns = `core`
                )->a( n = `src`   v = `sap-icon://pharmacy`
                )->a( n = `class` v = `size2`
                )->a( n = `color` v = `#64E4CE`
                )->ele( n = `layoutData` ns = `core`
                    )->tag( `FlexItemData`
                        )->a( n = `growFactor` v = `1`

                )->end(
            )->end(

            )->ele( n = `Icon` ns = `core`
                )->a( n = `src`   v = `sap-icon://electrocardiogram`
                )->a( n = `class` v = `size3`
                )->a( n = `color` v = `#E69A17`
                )->ele( n = `layoutData` ns = `core`
                    )->tag( `FlexItemData`
                        )->a( n = `growFactor` v = `1`

                )->end(
            )->end(

            )->ele( n = `Icon` ns = `core`
                )->a( n = `src`   v = `sap-icon://doctor`
                )->a( n = `class` v = `size4`
                )->a( n = `color` v = `#1C4C98`
                )->ele( n = `layoutData` ns = `core`
                    )->tag( `FlexItemData`
                        )->a( n = `growFactor` v = `1`

                )->end(
            )->end(

            )->ele( n = `Icon` ns = `core`
                )->a( n = `src`   v = `sap-icon://stethoscope`
                )->a( n = `class` v = `size5`
                )->a( n = `color` v = `#8875E7`
                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = temp1 )
                )->ele( n = `layoutData` ns = `core`
                    )->tag( `FlexItemData`
                        )->a( n = `growFactor` v = `1` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
